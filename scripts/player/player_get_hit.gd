extends State

@export var push_speed: float = 4.0
@export var push_duration: float = 0.5

@export_group("Camera Adjustments - Front Hit")
@export var hit_front_dolly_distance: float = 1.4
@export var hit_front_cam_offset_y: float = -0.15
@export var hit_front_cam_pitch: float = -5.0

@export_group("Camera Adjustments - Back Hit")
@export var hit_back_dolly_distance: float = 0.4
@export var hit_back_cam_offset_y: float = -0.2
@export var hit_back_cam_pitch: float = 8.0

@export_group("Camera Timing")
@export var hit_cam_duration_down: float = 0.35
@export var hit_cam_duration_up: float = 0.45

@export_group("Hit Timing")
@export var min_hit_duration: float = 0.65
@export var max_hit_duration: float = 0.9

var elapsed_time: float = 0.0
var direction: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var camera_raised: bool = false
var _anim_finished: bool = false
var _transition_emitted: bool = false

func _enter() -> void:
	print(name)
	owner.cancel_aim()
	stop_moving()
	
	# Clear static Motion variables to prevent lingering movement velocity
	Motion.input_dir = Vector2.ZERO
	Motion.direction = Vector3.ZERO
	Motion.velocity = Vector3.ZERO
	
	# Play Rookie Lee get hit voice line and physical hit sound
	SoundManager.play_3d("vo_leon_gethit", owner)
	SoundManager.play_3d("leon_gethit", owner)
	
	# Play Anchalee worried voiceline 1.0 second after player gets hit
	var timer = owner.get_tree().create_timer(1.0, false)
	timer.timeout.connect(func():
		var followers = owner.get_tree().get_nodes_in_group("Anchalee")
		if followers.size() > 0:
			var follower = followers[0]
			if is_instance_valid(follower):
				var health = follower.get("health")
				if health != null and health > 0:
					SoundManager.play_3d("vo_anchalee_player_gethit", follower)
	)
	
	# Muffle the music bus when player is hit
	SoundManager.set_bus_muffled("Music", true)
	
	# Mark the player as stunned (makes them temporarily invulnerable)
	owner.is_stunned = true
	
	# Disable player hitboxes so zombies can't detect overlap during flinch
	if owner.has_method("set_hitboxes_enabled"):
		owner.set_hitboxes_enabled(false)
	else:
		_set_player_hitbox_areas_monitoring(false)
	
	elapsed_time = 0.0
	camera_raised = false
	_anim_finished = false
	_transition_emitted = false
	
	# Apply damage if not already done by take_damage
	if not owner.hit_damage_already_applied:
		if owner.Hit_info.bullet and owner.Hit_info.bullet.has_node("HitboxZone"):
			owner.lost_HP(owner.Hit_info.bullet.get_node("HitboxZone").base_damage)
		else:
			owner.lost_HP(5) # default fallback damage
			
	# Play the appropriate animation based on hitbox location
	var location = String(owner.Hit_info.location).to_lower() if owner.Hit_info.location != null else "front"
	
	# Travel to Hit state in the root machine
	var root_playback = owner.anim.get("parameters/playback")
	if root_playback:
		root_playback.travel("Hit")
		
	# Travel to the specific hit animation in the Hit sub-machine
	var hit_playback = owner.anim.get("parameters/Hit/playback")
	if hit_playback:
		if location == "back":
			hit_playback.start("Hit_Back")
		else:
			hit_playback.start("Hit_Front")
		
	# Calculate push direction
	calculate_push_direction(location)
	
	# Start camera transition (directional pitch reaction & dolly back)
	var cam = owner.camera
	if cam:
		var target_offset_y = hit_front_cam_offset_y if location != "back" else hit_back_cam_offset_y
		var target_pitch = hit_front_cam_pitch if location != "back" else hit_back_cam_pitch
		var target_spring = hit_front_dolly_distance if location != "back" else hit_back_dolly_distance
		
		if cam.has_method("set_action_offset_y"):
			cam.set_action_offset_y(target_offset_y, hit_cam_duration_down)
		if cam.has_method("set_action_pitch"):
			cam.set_action_pitch(target_pitch, hit_cam_duration_down)
		if cam.has_method("set_action_spring_length"):
			cam.set_action_spring_length(target_spring, hit_cam_duration_down)
		if cam.has_method("trigger_get_hit_shake"):
			cam.trigger_get_hit_shake(location)
	
	# Listen for animation end to transition (filtered by animation name)
	if not owner.anim.animation_finished.is_connected(_on_hit_anim_finished):
		owner.anim.animation_finished.connect(_on_hit_anim_finished)

func _on_hit_anim_finished(anim_name: StringName) -> void:
	var s = String(anim_name).to_lower()
	if "hit" in s or "ded" in s or "dead" in s:
		_anim_finished = true

func _exit() -> void:
	# Unmuffle the music bus when recovering
	SoundManager.set_bus_muffled("Music", false)
	
	owner.Hit_info.location = null
	owner.Hit_info.bullet = null
	owner.hit_damage_already_applied = false
	if "pending_die_after_hit" in owner:
		owner.pending_die_after_hit = false
	owner.is_stunned = false
	owner.aim_blocked_until_release = false
	
	# Re-enable player hitboxes
	if is_instance_valid(owner) and owner.has_method("set_hitboxes_enabled"):
		owner.set_hitboxes_enabled(true)
	else:
		_set_player_hitbox_areas_monitoring(true)
	
	# Disconnect animation callback
	if owner.anim and owner.anim.animation_finished.is_connected(_on_hit_anim_finished):
		owner.anim.animation_finished.disconnect(_on_hit_anim_finished)
	
	# Reset camera if not already smoothly raised back
	var cam = owner.camera
	if cam and not camera_raised:
		if cam.has_method("set_action_offset_y"):
			cam.set_action_offset_y(0.0, 0.25)
		if cam.has_method("set_action_pitch"):
			cam.set_action_pitch(0.0, 0.25)
		if cam.has_method("set_action_spring_length"):
			cam.set_action_spring_length(0.0, 0.25)
			
	# Clear static Motion velocity so resuming locomotion starts clean
	Motion.velocity = Vector3.ZERO

func _update(delta: float) -> void:
	elapsed_time += delta
	
	# Mute input motion during hit state so held keys cannot buffer movement
	Motion.input_dir = Vector2.ZERO
	Motion.direction = Vector3.ZERO
	Motion.velocity = Vector3.ZERO
	
	# Handle push velocity during push_duration
	if elapsed_time < push_duration:
		# Pushing the player
		velocity.x = direction.x * push_speed
		velocity.z = direction.z * push_speed
	else:
		# Stop push movement, decelerate to 0
		velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
		
		# Raise camera back smoothly
		if not camera_raised:
			camera_raised = true
			var cam = owner.camera
			if cam:
				if cam.has_method("set_action_offset_y"):
					cam.set_action_offset_y(0.0, hit_cam_duration_up)
				if cam.has_method("set_action_pitch"):
					cam.set_action_pitch(0.0, hit_cam_duration_up)
				if cam.has_method("set_action_spring_length"):
					cam.set_action_spring_length(0.0, hit_cam_duration_up)
		
	# Apply gravity if not on floor
	if not owner.is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
		
	owner.velocity = velocity
	
	# Check if root AnimationTree left "Hit" (transitioned to "Main")
	var root_pb = owner.anim.get("parameters/playback")
	var root_left_hit = false
	if root_pb:
		var root_node = String(root_pb.get_current_node())
		if root_node != "Hit":
			root_left_hit = true
	
	# Enforce minimum lockout duration (0.65s) before allowing state exit
	var can_exit = (elapsed_time >= min_hit_duration) and (_anim_finished or root_left_hit or elapsed_time >= max_hit_duration)
	
	if can_exit and not _transition_emitted:
		_transition_emitted = true
		
		# Fatal check
		if owner.HP <= 0 or ("pending_die_after_hit" in owner and owner.pending_die_after_hit):
			finished.emit("Die")
			return
			
		var is_aim = Input.is_action_pressed("aim")
		if is_aim and is_instance_valid(owner) and owner.has_method("can_aim") and owner.can_aim():
			owner.aim_blocked_until_release = false
			finished.emit("Aim")
			return
			
		var raw_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var is_move = raw_input.length() > 0.1 or Input.is_action_pressed("ui_up") or Input.is_action_pressed("ui_down") or Input.is_action_pressed("ui_left") or Input.is_action_pressed("ui_right")
		if is_move:
			finished.emit("Run")
		else:
			finished.emit("Idle")

func stop_moving() -> void:
	velocity = Vector3.ZERO
	owner.velocity = Vector3.ZERO
	Motion.velocity = Vector3.ZERO

func calculate_push_direction(location: String) -> void:
	var input_dir = Vector2.ZERO
	if location == "front":
		# Hit from front: push player back (move backwards relative to player facing direction)
		input_dir = Vector2(0, 1)
	elif location == "back":
		# Hit from back: push player forward (move forwards relative to player facing direction)
		input_dir = Vector2(0, -1)
	else:
		# Default fallback: push player back
		input_dir = Vector2(0, 1)
		
	direction = owner.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)
	direction = direction.normalized()

func _set_player_hitbox_areas_monitoring(enabled: bool) -> void:
	if not owner:
		return
	if "hitboxF" in owner and owner.hitboxF:
		owner.hitboxF.set_deferred("monitoring", enabled)
		owner.hitboxF.set_deferred("monitorable", enabled)
	if "hitboxB" in owner and owner.hitboxB:
		owner.hitboxB.set_deferred("monitoring", enabled)
		owner.hitboxB.set_deferred("monitorable", enabled)
	var nodes = owner.get_tree().get_nodes_in_group("player_hitbox")
	for area in nodes:
		if area is Area3D:
			# Modify both monitoring and monitorable so they neither scan nor are scanned
			area.set_deferred("monitoring", enabled)
			area.set_deferred("monitorable", enabled)

func _set_all_enemy_hitboxes(enabled: bool) -> void:
	if not owner or not owner.is_inside_tree():
		return
	var areas = owner.get_tree().get_nodes_in_group("enemy_attack")
	for area in areas:
		if area is Area3D:
			area.set_deferred("monitoring", enabled)
			area.set_deferred("monitorable", enabled)
