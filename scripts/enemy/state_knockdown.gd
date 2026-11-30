class_name StateKnockdown
extends EnemyState

enum Phase { NONE, ACT3, ACT4, ACT5, DONE }

@export var knockdown_duration: float = 2.0
@export var slip_forward_speed: float = 2.0
@export var act3_push_speed: float = 2.0
@export var act3_push_min_speed: float = 1.5
@export var special_l_push_speed: float = 2.0
@export var special_r_push_speed: float = 2.0
@export var swing_shot_push_speed: float = 2.0
@export var shotgun_special_push_speed: float = 1.5
@export var splash_push_radius: float = 1.0
@export var splash_push_damage: int = 0

@export_group("Act 3 Windup & Juice Settings")
@export var act3_enable_windup_hold: bool = true                     ## Enable dramatic freeze & cartoony mesh pop before launch
@export_range(0.05, 0.25, 0.01) var act3_windup_duration: float = 0.12 ## Windup freeze duration on takedown impact (seconds)
@export_range(0.0, 0.2, 0.01) var act3_windup_anim_speed: float = 0.05 ## Animation speed scale during freeze phase
@export_range(1.0, 3.0, 0.1) var act3_release_acceleration_curve: float = 1.6 ## Exponential acceleration curve on release launch
@export_range(1.0, 1.8, 0.05) var act3_mesh_stretch_factor: float = 1.35 ## Cartoony squash & stretch multiplier
@export_range(5.0, 30.0, 1.0) var act3_mesh_shake_frequency: float = 24.0 ## Micro-shake vibration frequency (Hz)
@export_range(0.02, 0.15, 0.01) var act3_mesh_shake_amplitude: float = 0.06 ## Micro-shake vibration displacement (meters)

@export_group("Wall Anti-Clipping Settings")
@export var enable_wall_clearance: bool = true                        ## Enable raycasting to prevent zombie from clipping through walls during takedown/knockdown
@export_range(0.5, 1.5, 0.05) var min_wall_clearance: float = 1.05   ## Minimum required distance behind zombie to prevent mesh clipping into walls (meters)
@export_range(0.1, 0.8, 0.05) var wall_slide_friction_factor: float = 0.40 ## Speed multiplier when sliding along a wall (friction reduction)


var knockdown_mode: String = "NORMAL" # "NORMAL", "SPECIAL_LEG_SHOT", "SPECIAL_FOOT_HEAD", etc.
var stun_type: String  = "head"
var skip_act3: bool    = false
var knockdown_type: String = "head"

var special_side: String = "L"
var start_offset_override: float = 0.0
var push_direction: Vector3 = Vector3.ZERO

var _phase: Phase = Phase.NONE
var _timer: float = 0.0
var _anim_duration: float = 0.0
var _pushed_enemies: Array[Node] = []
var _act3_timer: float = 0.0
var _act3_has_started_flying: bool = false
var _act3_failsafe_timer: float = 0.0
var _travelled_to_getup_end: bool = false
var _default_act3_timescales: Dictionary = {}

const ACT3_ANIM_NODES: Array[String] = [
	"Hit Leg act 3-take down for head",
	"Hit Leg act 3 (Take_down)",
	"Hit RightLeg act 3 (Take_down)",
	"HIT head act 3-take down Special_L",
	"HIT head act 3-take down Special for Attack Swing Leg Shot",
	"HIT RightLeg act 3-take down Special_R",
	"HIT head act 3-take down Special for Shotgun",
]

const SPECIAL_ACT3_NODES: Array[String] = [
	"HIT head act 3-take down Special_L",
	"HIT head act 3-take down Special for Attack Swing Leg Shot",
	"HIT RightLeg act 3-take down Special_R",
	"HIT head act 3-take down Special for Shotgun",
]

func _cache_default_act3_timescales() -> void:
	if not enemy or not enemy.anim_tree:
		return
	for n in ACT3_ANIM_NODES:
		var path = "parameters/hit/hit_takedown/" + n + "/TimeScale/scale"
		var val = enemy.anim_tree.get(path)
		if val != null and typeof(val) in [TYPE_FLOAT, TYPE_INT] and float(val) > 0.0:
			if not _default_act3_timescales.has(n):
				_default_act3_timescales[n] = float(val)

func _check_wall_clearance(dir: Vector3, check_dist: float) -> Dictionary:
	var result := {
		"has_wall": false,
		"distance": check_dist,
		"normal": Vector3.ZERO,
		"hit_point": Vector3.ZERO
	}
	if not enemy or not enemy.is_inside_tree():
		return result
		
	var space_state = enemy.get_world_3d().direct_space_state
	if not space_state:
		return result
		
	var from_pos = enemy.global_position + Vector3(0, 0.6, 0)
	var ray_dir = dir.normalized()
	if ray_dir.length_squared() < 0.001:
		return result
		
	var to_pos = from_pos + ray_dir * check_dist
	var query = PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1) # Mask 1: World geometry / walls
	query.exclude = [enemy.get_rid()]
	
	var hit = space_state.intersect_ray(query)
	if hit and not hit.is_empty():
		result["has_wall"] = true
		result["hit_point"] = hit.position
		result["normal"] = hit.normal
		result["distance"] = from_pos.distance_to(hit.position)
	return result

func enter() -> void:
	_timer = 0.0
	_phase = Phase.ACT3
	_pushed_enemies.clear()
	_act3_timer = 0.0
	_act3_has_started_flying = false
	_act3_failsafe_timer = 0.0
	_travelled_to_getup_end = false
	_cache_default_act3_timescales()
	if enemy:
		enemy.reset_getup_conditions()
		if enemy.anim_player:
			enemy.anim_player.speed_scale = 1.0
		if enemy.has_method("trigger_impact_sway"):
			enemy.trigger_impact_sway(true)

	
	# Determine push direction and align enemy rotation
	var is_special = knockdown_mode in ["SPECIAL_LEG_SHOT", "SPECIAL_FOOT_HEAD", "SPECIAL_HEAD_FOOT", "SWING_SHOT"]
	var players = enemy.get_tree().get_nodes_in_group("player") if enemy else []
	var player = players[0] if players.size() > 0 else null
	if enemy and player and not is_special:
		var to_enemy = enemy.global_position - player.global_position
		to_enemy.y = 0.0
		if to_enemy.length() > 0.01:
			push_direction = to_enemy.normalized()
			
			# Rotate the enemy to face the player along the Y axis
			var to_player = player.global_position - enemy.global_position
			to_player.y = 0.0
			if to_player.length() > 0.01:
				var target_y = atan2(-to_player.x, -to_player.z)
				enemy.rotation.y = target_y
		else:
			push_direction = enemy.global_transform.basis.z
	elif enemy:
		push_direction = enemy.global_transform.basis.z
	else:
		push_direction = Vector3.ZERO
		
	# Check wall clearance in the fall direction and adjust position to avoid clipping
	if enable_wall_clearance and enemy:
		var fall_dir = push_direction.normalized()
		if fall_dir.length_squared() > 0.001:
			var wall_check = _check_wall_clearance(fall_dir, min_wall_clearance)
			if wall_check["has_wall"]:
				var wall_dist: float = wall_check["distance"]
				if wall_dist < min_wall_clearance:
					var deficit: float = min_wall_clearance - wall_dist
					var nudge_dir: Vector3 = wall_check["normal"]
					nudge_dir.y = 0.0
					if nudge_dir.length_squared() < 0.01:
						nudge_dir = -fall_dir
					else:
						nudge_dir = nudge_dir.normalized()
					enemy.move_and_collide(nudge_dir * deficit)

	if enemy:
		enemy.set_horizontal_velocity(Vector3.ZERO)
	print("[StateKnockdown] Knocked down. Mode: %s Zone: %s skip_act3=%s special_side=%s" % [knockdown_mode, stun_type, skip_act3, special_side])
	
	# Trigger Act 3 takedown/knockdown sounds & pain voiceline on launch
	if not skip_act3 and enemy:
		if enemy.has_method("play_takedown_launch_voiceline"):
			enemy.play_takedown_launch_voiceline()

		if knockdown_mode != "NORMAL":
			# Non-normal knockdown (stumble, leg shot, swing shot)
			if stun_type == "head":
				SoundManager.play_3d("zombie_hit_head_act_3_takedown", enemy, 0.0, -1.0, enemy.custom_pitch_scale)
			else:
				SoundManager.play_3d("zombie_hit_leg_act_3_takedown", enemy, 0.0, -1.0, enemy.custom_pitch_scale)



				
	if skip_act3:
		_start_act4()
		return
		
	var start_offset: float = 0.0
	
	if knockdown_mode == "SPECIAL_LEG_SHOT":
		knockdown_type = stun_type
		start_offset = start_offset_override
		if enemy and enemy.anim_tree:
			if special_side == "L":
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", true)
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", true) # fallback/compatibility
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			else:
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", true)
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
				enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
	elif knockdown_mode == "SPECIAL_FOOT_HEAD":
		knockdown_type = stun_type
		start_offset = 1.25
		if enemy and enemy.anim_tree:
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", true)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
	elif knockdown_mode == "SPECIAL_HEAD_FOOT":
		knockdown_type = stun_type
		start_offset = 0.0 # Standard start
		if enemy and enemy.anim_tree:
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", true)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
	elif knockdown_mode == "SWING_SHOT":
		knockdown_type = stun_type
		start_offset = 0.0
		if enemy and enemy.anim_tree:
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", true)
	elif knockdown_mode == "SPECIAL_SHOTGUN":
		knockdown_type = "head"
		start_offset = 0.0
		skip_act3 = false
		if enemy and enemy.anim_tree:
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
	else:
		# Normal
		skip_act3 = false
		if enemy and enemy.anim_tree:
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
			enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
			
		if stun_type == "head":
			knockdown_type = "head"
			start_offset = 0.0
		else:
			knockdown_type = stun_type
			start_offset = 0.0
			
	if knockdown_mode == "SWING_SHOT":
		_force_anim_instant("HIT head act 3-take down Special for Attack Swing Leg Shot", "hit/hit_takedown")
	elif knockdown_mode == "SPECIAL_SHOTGUN":
		_force_anim_instant("HIT head act 3-take down Special for Shotgun", "hit/hit_takedown")
	elif knockdown_mode == "SPECIAL_LEG_SHOT":
		if special_side == "L":
			_force_anim_instant("HIT head act 3-take down Special_L", "hit/hit_takedown")
		else:
			_force_anim_instant("HIT RightLeg act 3-take down Special_R", "hit/hit_takedown")
	elif knockdown_mode == "SPECIAL_HEAD_FOOT":
		_force_anim_instant("HIT head act 3-take down Special for leg", "hit/hit_takedown")
	else:
		# Travel directly to the Act 3 animation state node so it transitions immediately
		var act3_state = _get_act3_state_node_name()
		_force_anim_instant(act3_state, "hit/hit_takedown")
	
	if start_offset > 0.0 and enemy and enemy.anim_tree:
		enemy.anim_tree.advance(start_offset)
		
func _start_act4() -> void:
	if enemy and (enemy.is_takedown_defeat or enemy.current_hp <= 0):
		enemy._trigger_defeat()
		return
	_phase = Phase.ACT4
	_timer = 0.0
	var loop_anim: String = enemy.anim_set.takedown_idle(knockdown_type)
	_force_anim(loop_anim, "hit/hit_takedown")
	
	if enemy:
		enemy.set_horizontal_velocity(Vector3.ZERO)
		
		# Ensure safe wall clearance once resting on the ground in Act 4
		if enable_wall_clearance:
			var fall_dir = push_direction.normalized()
			if fall_dir.length_squared() > 0.001:
				var wall_check = _check_wall_clearance(fall_dir, min_wall_clearance)
				if wall_check["has_wall"] and wall_check["distance"] < min_wall_clearance:
					var deficit = min_wall_clearance - wall_check["distance"]
					var nudge_dir: Vector3 = wall_check["normal"]
					nudge_dir.y = 0.0
					if nudge_dir.length_squared() < 0.01:
						nudge_dir = -fall_dir
					else:
						nudge_dir = nudge_dir.normalized()
					enemy.move_and_collide(nudge_dir * deficit)

		# Play hit ground sound
		SoundManager.play_3d("Region_Zombie_Hitground_Sound", enemy, 0.0, -1.0, enemy.custom_pitch_scale)
		# If leg hit, play loop struggle
		if knockdown_type != "head":
			SoundManager.play_3d("zombie_hit_leg_act_2_loop", enemy, 0.0, -1.0, enemy.custom_pitch_scale)

func _start_act5() -> void:
	_phase = Phase.ACT5
	_timer = 0.0
	if enemy:
		enemy.set_horizontal_velocity(Vector3.ZERO)
		
		# Play getup reaction sound
		if knockdown_type == "head":
			SoundManager.play_3d("zombie_hit_head_act_5_getup", enemy, 0.0, -1.0, enemy.custom_pitch_scale)
		else:
			SoundManager.play_3d("zombie_hit_leg_act_5_getup", enemy, 0.0, -1.0, enemy.custom_pitch_scale)
			
	var getup_anim = enemy.anim_set.get_up_anim(knockdown_type)
	_force_anim(getup_anim, "hit/hit_takedown")
	
	# Reset travel flag at start of act 5
	_travelled_to_getup_end = false
	
	if enemy and enemy.anim_player and enemy.anim_player.has_animation(getup_anim):
		var anim_len = enemy.anim_player.get_animation(getup_anim).length
		var speed: float = 1.0
		if enemy.anim_tree:
			var speed_val = enemy.anim_tree.get("parameters/hit/hit_takedown/" + getup_anim + "/TimeScale/scale")
			if typeof(speed_val) in [TYPE_FLOAT, TYPE_INT] and float(speed_val) > 0.0:
				speed = float(speed_val)
		_anim_duration = anim_len / speed
	else:
		_anim_duration = 1.0

func exit() -> void:
	if enemy:
		enemy.set_horizontal_velocity(Vector3.ZERO)
		if enemy.is_takedown_defeat or enemy.current_hp <= 0:
			enemy._trigger_defeat()
	if enemy and enemy.anim_tree:
		enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special", false)
		enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_2", false)
		enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_L", false)
		enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Special_R", false)
		enemy.anim_tree.set("parameters/hit/hit_takedown/conditions/Swing_shot", false)
		_reset_all_act3_anim_timescales()
		
	skip_act3 = false
	knockdown_mode = "NORMAL"
	_phase = Phase.DONE

func physics_update(delta: float) -> void:
	var current_node = ""
	if enemy and enemy.anim_tree:
		var pb = enemy.anim_tree.get("parameters/hit/hit_takedown/playback")
		if pb:
			var node = pb.get_current_node()
			if node != null: current_node = String(node)
			
	var act4_anim = enemy.anim_set.takedown_idle(knockdown_type)
	var act5_anim = enemy.anim_set.get_up_anim(knockdown_type)

	match _phase:
		Phase.ACT3:
			_act3_failsafe_timer += delta
			var is_flying_node = current_node in ACT3_ANIM_NODES
			if is_flying_node:
				_act3_has_started_flying = true
				_act3_timer += delta
				if enemy:
					var duration = _get_act3_anim_duration(current_node)
					var base_speed = act3_push_speed
					var min_speed = act3_push_min_speed
					var dir = push_direction
					
					if "Special_L" in current_node:
						base_speed = special_l_push_speed
						if act3_push_speed > 0.0:
							min_speed = special_l_push_speed * (act3_push_min_speed / act3_push_speed)
					elif "Special_R" in current_node:
						base_speed = special_r_push_speed
						if act3_push_speed > 0.0:
							min_speed = special_r_push_speed * (act3_push_min_speed / act3_push_speed)
					elif "Special for Shotgun" in current_node:
						base_speed = shotgun_special_push_speed
						if act3_push_speed > 0.0:
							min_speed = shotgun_special_push_speed * (act3_push_min_speed / act3_push_speed)
					elif "Attack Swing Leg Shot" in current_node:
						base_speed = swing_shot_push_speed
						if act3_push_speed > 0.0:
							min_speed = swing_shot_push_speed * (act3_push_min_speed / act3_push_speed)
						dir = -enemy.global_transform.basis.z

					# Act 3 Launch Phase: Explosive Launch Acceleration from stored energy
					var default_ts: float = _default_act3_timescales.get(current_node, 1.0)
					_set_act3_anim_timescale(current_node, default_ts)
					var rel_pct = clamp(_act3_timer / duration, 0.0, 1.0) if duration > 0.0 else 1.0

					# Ramp launch velocity rapidly over first 0.15s of launch
					var accel = pow(clamp(_act3_timer / 0.15, 0.0, 1.0), act3_release_acceleration_curve)
					var current_speed = base_speed * accel

					if rel_pct > 0.25:
						var t_factor = (rel_pct - 0.25) / 0.75
						var decel_target = min_speed * max(0.0, 1.0 - t_factor)
						current_speed = lerp(current_speed, decel_target, t_factor)

					# Act 3 Wall collision handling & sliding with physical friction
					if enable_wall_clearance:
						var wall_check = _check_wall_clearance(dir, min_wall_clearance)
						if wall_check["has_wall"]:
							var w_dist: float = wall_check["distance"]
							if w_dist < min_wall_clearance:
								var w_norm: Vector3 = wall_check["normal"]
								w_norm.y = 0.0
								if w_norm.length_squared() > 0.01:
									w_norm = w_norm.normalized()
									var slide_dir = dir.slide(w_norm)
									slide_dir.y = 0.0
									var slide_strength = slide_dir.length()
									if slide_strength > 0.05:
										dir = slide_dir.normalized()
										current_speed = current_speed * slide_strength * wall_slide_friction_factor
									else:
										current_speed = 0.0
								else:
									current_speed = 0.0
						elif enemy.is_on_wall():
							var wall_norm = enemy.get_wall_normal()
							wall_norm.y = 0.0
							if wall_norm.length_squared() > 0.01:
								wall_norm = wall_norm.normalized()
								var slide_dir = dir.slide(wall_norm)
								slide_dir.y = 0.0
								var slide_strength = slide_dir.length()
								if slide_strength > 0.05:
									dir = slide_dir.normalized()
									current_speed = current_speed * slide_strength * wall_slide_friction_factor
								else:
									current_speed = 0.0

					enemy.set_horizontal_velocity(dir * current_speed)

					
					# Detect and push other enemies (only during active Act 3 flying before Act 4 blend starts)
					if _act3_timer >= 0.2 and is_flying_node and current_node != act4_anim:
						var other_enemies = enemy.get_tree().get_nodes_in_group("enemies")
						for other in other_enemies:
							if other == enemy or other.is_defeated or other in _pushed_enemies:
								continue
							var dist = enemy.global_position.distance_to(other.global_position)
							if dist < splash_push_radius:
								_pushed_enemies.append(other)
								var push_dir = (other.global_position - enemy.global_position).normalized()
								push_dir.y = 0.0
								push_dir = push_dir.normalized()
								other.take_hit({
									"damage": splash_push_damage,
									"hit_type": "push",
									"hit_direction": push_dir,
									"source": enemy
								})


					
			else:
				if enemy:
					enemy.set_horizontal_velocity(Vector3.ZERO)
					
			# Wait for AnimationTree to automatically transition to Act 4
			# Since we queued travel() for Head, it will take the user's crossfade arrow to Head Act 4!
			var act3_dur = _get_act3_anim_duration(current_node)
			var can_exit_act3 = (_act3_has_started_flying and _act3_timer >= 0.25) or (_act3_failsafe_timer >= 2.0)
			if can_exit_act3 and (current_node == act4_anim or _act3_timer >= act3_dur or _act3_failsafe_timer >= 2.0):
				if enemy and (enemy.is_takedown_defeat or enemy.current_hp <= 0):
					enemy._trigger_defeat()
					return
				_start_act4()
				
		Phase.ACT4:
			if enemy:
				enemy.set_horizontal_velocity(Vector3.ZERO)
				if enemy.is_takedown_defeat or enemy.current_hp <= 0:
					enemy._trigger_defeat()
					return
			_timer += delta
			if _timer >= knockdown_duration:
				_start_act5()
				
		Phase.ACT5:
			if enemy:
				enemy.set_horizontal_velocity(Vector3.ZERO)
				if enemy.is_takedown_defeat or enemy.current_hp <= 0:
					enemy._trigger_defeat()
					return
			_timer += delta
			if _timer >= 0.4 and not _travelled_to_getup_end:
				_travelled_to_getup_end = true
				if enemy and enemy.anim_tree:
					var act2_skip_val = enemy.anim_tree.get("parameters/hit/Getup_End/conditions/act2_skip")
					if act2_skip_val == false:
						var pb = enemy.anim_tree.get("parameters/hit/playback")
						if pb:
							pb.travel("Getup_End")
						var child_pb = enemy.anim_tree.get("parameters/hit/Getup_End/playback")
						if child_pb:
							var getup_anim = enemy.anim_set.get_up_anim(knockdown_type)
							child_pb.travel(getup_anim)

			if _timer >= 0.5:
				if enemy and (enemy.is_takedown_defeat or enemy.current_hp <= 0):
					enemy._trigger_defeat()
					return
				var hunt = state_machine._states.get("StateHunt")
				if hunt:
					var remain = max(_anim_duration - 0.5, 0.5)
					hunt.trigger_getup_block(remain)
				state_machine.transition_to("StateHunt")

func handle_hit(hit_data: Dictionary) -> String:
	if _phase == Phase.ACT5 and _timer >= 0.5:
		var zone: String = hit_data.get("hit_zone", "body")
		match zone:
			"head", "foot", "left_foot", "right_foot":
				return "StateTakedownable"
			_:
				return "StateStun"
	return ""

func _get_act3_anim_duration(node_name: String) -> float:
	if not enemy:
		return 1.0
	var timescale_path = "parameters/hit/hit_takedown/" + node_name + "/TimeScale/scale"
	var ts = enemy.anim_tree.get(timescale_path) if enemy.anim_tree else null
	var ts_scale: float = float(ts) if (typeof(ts) in [TYPE_FLOAT, TYPE_INT] and float(ts) > 0.0) else 1.0

	if enemy.anim_tree and enemy.anim_tree.tree_root is AnimationNodeStateMachine:
		var root_sm := enemy.anim_tree.tree_root as AnimationNodeStateMachine
		var hit_sm = root_sm.get_node("hit") if root_sm.has_node("hit") else null
		var td_sm = hit_sm.get_node("hit_takedown") if (hit_sm is AnimationNodeStateMachine and hit_sm.has_node("hit_takedown")) else null
		var bt = td_sm.get_node(node_name) if (td_sm is AnimationNodeStateMachine and td_sm.has_node(node_name)) else null
		if bt is AnimationNodeBlendTree and bt.has_node("Animation"):
			var anim_node = bt.get_node("Animation")
			if anim_node is AnimationNodeAnimation and anim_node.use_custom_timeline and anim_node.timeline_length > 0.0:
				return anim_node.timeline_length / ts_scale

	if not enemy.anim_player:
		return 1.0
	var anim_name = ""
	match node_name:
		"Hit Leg act 3-take down for head", "HIT head act 3-take down Special for Attack Swing Leg Shot", "HIT head act 3-take down Special for Shotgun":
			anim_name = "HIT head act 3-take down"
		"Hit Leg act 3 (Take_down)", "HIT head act 3-take down Special_L":
			anim_name = "Hit Leg act 3 (Take_down)"
		"Hit RightLeg act 3 (Take_down)", "HIT RightLeg act 3-take down Special_R":
			anim_name = "Hit RightLeg act 3 (Take_down)"
			
	if anim_name != "" and enemy.anim_player.has_animation(anim_name):
		return enemy.anim_player.get_animation(anim_name).length / ts_scale
	return 1.0

func _get_act3_state_node_name() -> String:
	match knockdown_type:
		"left_foot", "foot": return "Hit Leg act 3 (Take_down)"
		"right_foot":        return "Hit RightLeg act 3 (Take_down)"
		_:                   return "Hit Leg act 3-take down for head"

func is_playing_special_act3() -> bool:
	if _phase != Phase.ACT3:
		return false
	
	if knockdown_mode in ["SPECIAL_LEG_SHOT", "SWING_SHOT", "SPECIAL_SHOTGUN"]:
		return true
		
	var current_node = ""
	if enemy and enemy.anim_tree:
		var pb = enemy.anim_tree.get("parameters/hit/hit_takedown/playback")
		if pb:
			var node = pb.get_current_node()
			if node != null: current_node = String(node)
	return current_node in SPECIAL_ACT3_NODES


func _set_act3_anim_timescale(node_name: String, speed: float) -> void:
	if not enemy or not enemy.anim_tree or node_name == "":
		return
	var path = "parameters/hit/hit_takedown/" + node_name + "/TimeScale/scale"
	if enemy.anim_tree.get(path) != null:
		enemy.anim_tree.set(path, speed)


func _reset_all_act3_anim_timescales() -> void:
	if not enemy or not enemy.anim_tree:
		return
	for n in ACT3_ANIM_NODES:
		var path = "parameters/hit/hit_takedown/" + n + "/TimeScale/scale"
		if enemy.anim_tree.get(path) != null:
			var default_ts: float = _default_act3_timescales.get(n, 1.0)
			enemy.anim_tree.set(path, default_ts)
