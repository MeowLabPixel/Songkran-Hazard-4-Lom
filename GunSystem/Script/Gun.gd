extends Node3D
class_name Gun

@export var gun_name: String = "Water pistol"
@export var camera: Camera3D
@export var spawn_point: Node3D
@export var shot_vfx_scene: PackedScene
@export var hit_vfx_scene: PackedScene
@export var muzzle_vfx_scene: PackedScene

@export_group("VFX Customization")
@export var muzzle_scale: Vector3 = Vector3.ONE
@export var muzzle_offset: Vector3 = Vector3.ZERO
@export var impact_scale: Vector3 = Vector3.ONE
@export var impact_offset: Vector3 = Vector3.ZERO
@export var muzzle_animation_name: String = ""
@export var impact_animation_name: String = ""

@export_group("Recoil & Juice Settings")
@export var enable_arm_recoil: bool = true
@export var recoil_pitch: float = 1.6
@export var recoil_yaw: float = 0.5
@export var camera_fov_kick: float = 1.8
@export var camera_shake: float = 0.04
@export var crosshair_shot_kick: float = 9.0
@export var mesh_kick_z: float = 0.10
@export var mesh_kick_x: float = 0.012
@export var mesh_kick_y: float = 0.015
@export var mesh_kick_pitch: float = 0.14
@export var mesh_kick_yaw: float = 0.025
@export var mesh_kick_roll: float = 0.035
@export var mesh_recoil_recovery_speed: float = 14.0

@export_group("Procedural Shoulder Recoil")
@export var shoulder_kick_z: float = 0.08
@export var shoulder_kick_pitch: float = 0.12

var mesh_offset_z: float = 0.0
var mesh_offset_x: float = 0.0
var mesh_offset_y: float = 0.0
var mesh_offset_pitch: float = 0.0
var mesh_offset_yaw: float = 0.0
var mesh_offset_roll: float = 0.0

var mesh_container: Node3D = null
var initial_mesh_pos: Vector3 = Vector3.ZERO
var initial_mesh_rot: Vector3 = Vector3.ZERO
var is_mesh_init: bool = false

var water_tank: GunController

@export_group("Gun Stats")
@export var damage: float = 10.0
@export var water_consumption: float = 2.0
@export var air_consumption: float = 10.0
@export var shoot_interval: float = 0.3
@export var pump_air_gain: float = 10.0
@export var max_air: float = 100.0
@export var super_threshold: float = 120.0

# Air
var air: float = 0.0

# Interval
var shoot_timer: float = 0.0
@export var aim_exit_lock_duration: float = -1.0

func get_aim_exit_lock_duration() -> float:
	return aim_exit_lock_duration if aim_exit_lock_duration >= 0.0 else shoot_interval

# Super shot
var is_super_ready: bool = false
var is_super_active: bool = false
var super_shot_time: float = 5.0
var super_timer: float = 0.0

# Accuracy
@export var min_spread: float = 0.5
@export var max_spread: float = 8.0
var current_spread: float = 0.0
var is_partial_air_shot: bool = false
var air_at_shot: float = 0.0
var is_firing: bool = false

# Object Pooling & Exclude Cache
@export var max_vfx_pool_size: int = 8
var _shot_vfx_pool: Array[Node] = []
var _muzzle_vfx_pool: Array[Node] = []
var _hit_vfx_pool: Array[Node] = []
var _shot_pool_idx: int = 0
var _muzzle_pool_idx: int = 0
var _hit_pool_idx: int = 0
var _cached_player_rids: Array = []
var _cached_player_node: Node = null

func _exit_tree() -> void:
	_shot_vfx_pool.clear()
	_muzzle_vfx_pool.clear()
	_hit_vfx_pool.clear()
	_cached_player_rids.clear()
	_cached_player_node = null

static var _last_hit_frame: int = -1
static var _hits_in_current_frame: int = 0

func _get_mesh_container() -> Node3D:
	if mesh_container and is_instance_valid(mesh_container):
		return mesh_container
	for child in get_children():
		if child is Node3D and child.name != "SpawnPoint":
			mesh_container = child
			return mesh_container
	return null

func _process(delta):
	var target_mesh = _get_mesh_container()
	if target_mesh:
		if not is_mesh_init:
			initial_mesh_pos = target_mesh.transform.origin
			initial_mesh_rot = target_mesh.rotation
			is_mesh_init = true
		
	# Smoothly return weapon mesh recoil offsets to rest position
	mesh_offset_z = lerpf(mesh_offset_z, 0.0, delta * mesh_recoil_recovery_speed)
	mesh_offset_x = lerpf(mesh_offset_x, 0.0, delta * mesh_recoil_recovery_speed)
	mesh_offset_y = lerpf(mesh_offset_y, 0.0, delta * mesh_recoil_recovery_speed)
	mesh_offset_pitch = lerpf(mesh_offset_pitch, 0.0, delta * mesh_recoil_recovery_speed)
	mesh_offset_yaw = lerpf(mesh_offset_yaw, 0.0, delta * mesh_recoil_recovery_speed)
	mesh_offset_roll = lerpf(mesh_offset_roll, 0.0, delta * mesh_recoil_recovery_speed)

	# Apply recoil transform to child mesh container
	if target_mesh:
		target_mesh.transform.origin = initial_mesh_pos + Vector3(mesh_offset_x, mesh_offset_y, mesh_offset_z)
		target_mesh.rotation = initial_mesh_rot + Vector3(-mesh_offset_pitch, mesh_offset_yaw, mesh_offset_roll)

	if shoot_timer > 0.0:
		shoot_timer -= delta

	if is_super_active:
		super_timer -= delta
		if super_timer <= 0.0 or air <= 0.0:
			is_super_active = false
			super_timer = 0.0
			on_super_end()
			
			# Play Superpump duration end sound
			SoundManager.play_2d("Superpump_Duration_End")
			
	update_accuracy()

func get_gun_name() -> String:
	return gun_name

func on_super_end():
	pass

func get_air_consumption() -> float:
	var base_consumption = air_consumption
	if get_tree().root.has_node("GameManager") and GameManager.difficulty == GameManager.Difficulty.CASUAL:
		return base_consumption * 0.5
	return base_consumption

func can_shoot() -> bool:
	var has_water = water_tank.current_water >= water_consumption if water_tank else false
	var has_air = air > 0.0
	return shoot_timer <= 0.0 and has_water and has_air

func play_shoot_sound(shoot_pos: Vector3) -> void:
	var pitch = randf_range(0.95, 1.05) if (SoundManager and SoundManager.enable_pitch_randomization) else 1.0
	SoundManager.play_3d("watergun_pistol_shoot", shoot_pos, 0.0, -1.0, pitch)
	if is_super_active:
		SoundManager.play_3d("watergun_pistol_Superpump_Shoot_Add", shoot_pos, 0.0, -1.0, pitch)

func _is_result_enemy(result: Dictionary) -> bool:
	var collider = result.get("collider")
	if collider == null:
		return false
	if collider is Area3D:
		var hz: HitboxZone = collider.get_node_or_null("HitboxZone")
		if hz and (hz.has_method("get_target") and hz.get_target() != null or hz._enemy != null or hz.get("_anchalee") != null or hz.get("_merchant") != null):
			return true
	var node: Node = collider
	while node:
		# If the entity uses a dedicated hitbox system (like Merchant), non-hitbox children should not be treated as enemy
		if node is Merchant or ("Merchant" in node.name) or node.is_in_group("requires_hitbox"):
			return false
		if node.is_in_group("enemy") or node.has_method("take_hit") or ("Enemy" in node.name) or ("Zombie" in node.name):
			if not node.is_in_group("player"):
				return true
		node = node.get_parent()
	return false

func play_hit_sound(result: Dictionary) -> void:
	if not result:
		return
	var current_frame = Engine.get_process_frames()
	if _last_hit_frame != current_frame:
		_last_hit_frame = current_frame
		_hits_in_current_frame = 0
	
	_hits_in_current_frame += 1
	if _hits_in_current_frame <= 2:
		var is_enemy = _is_result_enemy(result)
		var pitch = randf_range(0.92, 1.08) if (SoundManager and SoundManager.enable_pitch_randomization) else 1.0
		SoundManager.play_3d("watergun_hit", result.position, 0.0, -1.0, pitch, is_enemy)

func shoot():
	if not can_shoot():
		return
		
	# Register shot fired in GameManager
	if get_tree().root.has_node("GameManager"):
		get_tree().root.get_node("GameManager").register_shot_fired(water_consumption)

	# Play watergun shoot sounds
	var shoot_pos = spawn_point.global_position if spawn_point else global_position

	# Consume resources normally
	if water_tank:
		water_tank.current_water -= water_consumption
		water_tank.current_water = max(water_tank.current_water, 0.0)
	
	air_at_shot = air
	# Shotgun super pump is a charge shot whose 50 air was already paid upfront
	if not (self is ShotgunWaterGun and is_super_active):
		var needed_air = get_air_consumption()
		is_partial_air_shot = (air > 0.0 and air < needed_air)
		air -= needed_air
		air = max(air, 0.0)
		if is_super_active and air <= 0.0:
			is_super_active = false
			super_timer = 0.0
			on_super_end()
			SoundManager.play_2d("Superpump_Duration_End")

	apply_shot_feedback(shoot_pos)

	is_firing = true
	fire_projectiles()
	is_firing = false
	shoot_timer = shoot_interval

func get_effective_air_pct() -> float:
	if max_air <= 0.0:
		return 0.0
	if is_firing or shoot_timer > 0.0 or is_super_active:
		return air_at_shot / max_air
	return air / max_air

func apply_shot_feedback(shoot_pos: Vector3 = Vector3.ZERO) -> void:
	if shoot_pos == Vector3.ZERO:
		shoot_pos = spawn_point.global_position if spawn_point else global_position
	play_shoot_sound(shoot_pos)

	# Apply procedural arm recoil kick (independent from camera recoil)
	var gm = get_tree().root.get_node_or_null("GameManager") if get_tree() and get_tree().root.has_node("GameManager") else null
	var is_arm_enabled = enable_arm_recoil and (not gm or not ("enable_arm_recoil" in gm) or gm.enable_arm_recoil)
	
	if is_arm_enabled:
		mesh_offset_z += mesh_kick_z
		mesh_offset_pitch += mesh_kick_pitch
		mesh_offset_x += randf_range(-mesh_kick_x, mesh_kick_x)
		mesh_offset_y += randf_range(mesh_kick_y * 0.5, mesh_kick_y)
		mesh_offset_yaw += randf_range(-mesh_kick_yaw, mesh_kick_yaw)
		mesh_offset_roll += randf_range(-mesh_kick_roll, mesh_kick_roll)
		
		var player_node = _get_player_ref()
		if player_node and player_node.has_method("trigger_shoulder_recoil"):
			player_node.trigger_shoulder_recoil(shoulder_kick_z, shoulder_kick_pitch)
	
	var is_weakpoint_hit = _check_weakpoint_aim()
	var pc = _get_player_camera()
	if pc:
		var yaw_sign = 1.0 if randf() > 0.5 else -1.0
		pc.add_recoil(recoil_pitch, recoil_yaw * yaw_sign, camera_fov_kick, camera_shake, is_weakpoint_hit)
		
	var crosshairs = get_tree().get_nodes_in_group("crosshair")
	for ch in crosshairs:
		if ch.has_method("trigger_shot_kick"):
			ch.trigger_shot_kick(crosshair_shot_kick)

	# Trigger muzzle flash once per shot/burst
	trigger_muzzle_vfx()

func _schedule_pooled_vfx_hide(vfx_node: Node3D, delay: float) -> void:
	if not is_instance_valid(vfx_node):
		return
	var gen: int = int(vfx_node.get_meta("_vfx_gen", 0)) + 1
	vfx_node.set_meta("_vfx_gen", gen)
	var tree := get_tree()
	if tree:
		tree.create_timer(delay, false).timeout.connect(func():
			if is_instance_valid(vfx_node) and int(vfx_node.get_meta("_vfx_gen", 0)) == gen:
				vfx_node.visible = false
		)

func trigger_muzzle_vfx() -> void:
	if muzzle_vfx_scene and spawn_point:
		var muzzle_vfx: Node3D = _get_pooled_muzzle_vfx()
		if muzzle_vfx:
			muzzle_vfx.visible = true
			muzzle_vfx.global_transform = spawn_point.global_transform
			muzzle_vfx.position += spawn_point.global_transform.basis * muzzle_offset
			muzzle_vfx.scale = muzzle_scale
			
			_trigger_vfx_node(muzzle_vfx, muzzle_animation_name)
			_schedule_pooled_vfx_hide(muzzle_vfx, 1.2)

func trigger_player_shoot_animation() -> void:
	var p = _get_player_ref()
	if p and "anim" in p and p.anim:
		p.anim.set("parameters/Main/Aim/BlendTree/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		if p.has_method("notify_shot_fired"):
			p.notify_shot_fired()

func fire_projectiles():
	fire_pellet()

func _add_collision_objects_recursive(node: Node, exclude_array: Array):
	if node is CollisionObject3D:
		exclude_array.append(node.get_rid())
	for child in node.get_children():
		_add_collision_objects_recursive(child, exclude_array)

func fire_pellet(custom_spread: float = -1.0, custom_damage: float = -1.0, is_center: bool = false):
	var cast_data := _cast_pellet_ray(custom_spread)
	if not cast_data.is_empty():
		_resolve_pellet_hit(cast_data, custom_damage, is_center, 1)

func _cast_pellet_ray(custom_spread: float = -1.0) -> Dictionary:
	var tree := get_tree()
	if not tree:
		return {}
	var player = tree.get_first_node_in_group("player")
	var is_focused = player and (("focus_progress" in player and player.focus_progress >= 1.0) or ("focus_at_shot" in player and player.focus_at_shot >= 1.0))
	
	var effective_spread = custom_spread if custom_spread >= 0.0 else current_spread
	var horizontal_spread: float = 0.0
	var vertical_spread: float = 0.0
	if custom_spread >= 0.0:
		if custom_spread > 0.0:
			horizontal_spread = deg_to_rad(randf_range(-custom_spread, custom_spread))
			vertical_spread = deg_to_rad(randf_range(-custom_spread, custom_spread))
	elif self is ShotgunWaterGun:
		var sg = self as ShotgunWaterGun
		var active_spread = maxf(effective_spread, min_spread) * sg.get_air_scale(sg.low_air_max_spread_multiplier)
		if active_spread > 0.0:
			var v_mult = sg.vertical_spread_multiplier if "vertical_spread_multiplier" in sg else 0.25
			horizontal_spread = deg_to_rad(randf_range(-active_spread, active_spread))
			vertical_spread = deg_to_rad(randf_range(-active_spread * v_mult, active_spread * v_mult))
	elif not is_focused and effective_spread > 0.0:
		horizontal_spread = deg_to_rad(randf_range(-effective_spread, effective_spread))
		vertical_spread = deg_to_rad(randf_range(-effective_spread, effective_spread))
	
	var pc = _get_player_camera()
	var cam_basis = pc.get_forward_aim_basis() if (pc and pc.has_method("get_forward_aim_basis")) else (camera.global_transform.basis if camera else global_transform.basis)
	
	# Primary aim raycast directly from the camera through the screen crosshair
	var ray_origin: Vector3
	var ray_dir: Vector3
	if pc and ("camera" in pc) and pc.camera:
		var vp = pc.camera.get_viewport()
		var screen_size = vp.get_visible_rect().size if vp else Vector2(1280, 720)
		var screen_center = screen_size * 0.5
		var crosshair_speed = screen_size.y * 1.25
		var offset_pixels = Vector2(pc.aim_offset.x, pc.aim_offset.y) * crosshair_speed if ("aim_offset" in pc) else Vector2.ZERO
		var crosshair_center = screen_center + offset_pixels
		ray_origin = pc.camera.project_ray_origin(crosshair_center)
		ray_dir = pc.camera.project_ray_normal(crosshair_center)
	elif camera:
		ray_origin = camera.global_transform.origin
		ray_dir = -camera.global_transform.basis.z
	else:
		ray_origin = global_transform.origin
		ray_dir = -global_transform.basis.z
		
	if horizontal_spread != 0.0:
		ray_dir = ray_dir.rotated(cam_basis.y, horizontal_spread)
	if vertical_spread != 0.0:
		ray_dir = ray_dir.rotated(cam_basis.x, vertical_spread)

	# Advance raycast origin along camera sightline to the player hand (0.05m in front of hand / where player holds the gun)
	var ray_start: Vector3 = ray_origin
	var cam_forward = -cam_basis.z
	var denom = ray_dir.dot(cam_forward)
	if denom > 0.0001:
		var hand_pos = global_transform.origin
		var hand_depth = (hand_pos - ray_origin).dot(cam_forward) + 0.05
		var t_plane = hand_depth / denom
		if t_plane > 0.0:
			ray_start = ray_origin + ray_dir * t_plane

	var to: Vector3 = ray_origin + ray_dir * 1000.0	

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(ray_start, to)
	query.collision_mask = 1 | 2 | 8192 # Detect Layer 1 (World), Layer 2 (Weakpoints), and Layer 14 (Hitboxes). Excludes Layer 3 CharacterBody3D
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.hit_from_inside = true
	
	var exclude_nodes: Array = []
	var node: Node = self
	while node:
		if node is CollisionObject3D:
			exclude_nodes.append(node.get_rid())
		node = node.get_parent()
	
	_update_player_exclude_cache()
	exclude_nodes.append_array(_cached_player_rids)
	
	query.exclude = exclude_nodes
	
	var result: Dictionary = space_state.intersect_ray(query)
	var start_pos: Vector3 = spawn_point.global_transform.origin if spawn_point else ray_origin
	return {
		"result": result,
		"start_pos": start_pos,
		"to": to,
	}

func _resolve_pellet_hit(cast_data: Dictionary, custom_damage: float = -1.0, is_center: bool = false, blast_pellet_count: int = 1) -> void:
	var tree := get_tree()
	if not tree:
		return
	var result: Dictionary = cast_data.get("result", {})
	var start_pos: Vector3 = cast_data.get("start_pos", Vector3.ZERO)
	var end_pos: Vector3 = cast_data.get("to", Vector3.ZERO)
	
	var is_crit: bool = false
	var is_weakpoint: bool = false
	if result:
		end_pos = result.position
		# Apply damage to any enemy hit by the raycast
		var hit_info = _apply_damage_to_result(result, custom_damage, is_center, blast_pellet_count)
		is_crit = hit_info.get("is_crit", false)
		is_weakpoint = hit_info.get("is_weakpoint", false)
		# Play watergun hit SFX
		play_hit_sound(result)

	if shot_vfx_scene:
		var shot_vfx = _get_pooled_shot_vfx()
		if shot_vfx and shot_vfx.has_method("set_line"):
			shot_vfx.set_line(start_pos, end_pos)

	_draw_debug_raycast(start_pos, end_pos, result.size() > 0)

	if result and hit_vfx_scene:
		var hit_vfx: Node3D = _get_pooled_hit_vfx()
		if hit_vfx:
			hit_vfx.visible = true
			# Position and Align with Normal
			var normal = result.normal
			if normal.length_squared() < 0.01:
				normal = Vector3.UP
			hit_vfx.global_position = result.position + (normal * 0.01) # Slight offset to prevent clipping

			var up_dir = Vector3.UP
			if abs(normal.dot(Vector3.UP)) > 0.999:
				up_dir = Vector3.FORWARD
			hit_vfx.look_at(hit_vfx.global_position + normal, up_dir)
			
			# Apply custom offset (local to the hit orientation) and scale
			hit_vfx.position += hit_vfx.global_transform.basis * impact_offset
			hit_vfx.scale = impact_scale
			hit_vfx.reset_physics_interpolation()
			
			var shot_dir: Vector3 = (result.position - start_pos).normalized() if start_pos.distance_squared_to(result.position) > 0.0001 else Vector3.ZERO
			_trigger_vfx_node(hit_vfx, impact_animation_name, is_crit, is_weakpoint, shot_dir)
			_schedule_pooled_vfx_hide(hit_vfx, 3.0)

func _trigger_vfx_node(vfx_node: Node, anim_name: String = "", is_crit: bool = false, is_weakpoint: bool = false, shot_dir: Vector3 = Vector3.ZERO) -> void:
	if not vfx_node:
		return
	
	if vfx_node is VFXWaterSplatter:
		(vfx_node as VFXWaterSplatter).play(true, is_crit, is_weakpoint, shot_dir)
		return
	if vfx_node.has_method("play"):
		vfx_node.play(true, is_crit, is_weakpoint)
		return

	var crit_node = vfx_node.find_child("HitCore_Crit", true, false)
	var wind_node = vfx_node.find_child("Wind", true, false)
	var norm_nodes: Array = []
	for n_name in ["HitCore_Normal", "HitCore", "Hitsub"]:
		var found = vfx_node.find_child(n_name, true, false)
		if found:
			norm_nodes.append(found)

	# Trigger all GPUParticles3D
	if vfx_node is GPUParticles3D:
		var skip: bool = false
		if is_crit and norm_nodes.has(vfx_node):
			vfx_node.emitting = false
			if "visible" in vfx_node: vfx_node.visible = false
			skip = true
		elif not is_crit and (vfx_node == crit_node or (crit_node and crit_node.is_ancestor_of(vfx_node))):
			vfx_node.emitting = false
			if "visible" in vfx_node: vfx_node.visible = false
			skip = true
		elif vfx_node == wind_node or (wind_node and wind_node.is_ancestor_of(vfx_node)):
			if is_weakpoint:
				if "visible" in vfx_node: vfx_node.visible = true
				vfx_node.restart()
				vfx_node.emitting = true
			else:
				vfx_node.emitting = false
				if "visible" in vfx_node: vfx_node.visible = false
			skip = true
			
		if not skip:
			if "visible" in vfx_node: vfx_node.visible = true
			vfx_node.restart()
			vfx_node.emitting = true
	
	# Collect any sub_emitter targets so they aren't directly emitted
	var sub_emitters: Array = []
	if vfx_node is GPUParticles3D and vfx_node.sub_emitter != ^"":
		var target = vfx_node.get_node_or_null(vfx_node.sub_emitter)
		if target: sub_emitters.append(target)
	for p in vfx_node.find_children("*", "GPUParticles3D", true, false):
		if p is GPUParticles3D and p.sub_emitter != ^"":
			var target = p.get_node_or_null(p.sub_emitter)
			if target: sub_emitters.append(target)

	for child in vfx_node.find_children("*", "GPUParticles3D", true, false):
		if child is GPUParticles3D:
			if sub_emitters.has(child):
				continue
			if is_crit and norm_nodes.has(child):
				child.emitting = false
				if "visible" in child: child.visible = false
				continue
			elif not is_crit and (child == crit_node or (crit_node and crit_node.is_ancestor_of(child))):
				child.emitting = false
				if "visible" in child: child.visible = false
				continue
			elif child == wind_node or (wind_node and wind_node.is_ancestor_of(child)):
				if is_weakpoint:
					if "visible" in child: child.visible = true
					child.restart()
					child.emitting = true
				else:
					child.emitting = false
					if "visible" in child: child.visible = false
				continue
				
			if "visible" in child: child.visible = true
			child.restart()
			child.emitting = true

	# Trigger all AnimationPlayers (supports nested nodes like WaterMuzzle inside VFX_WaterSplatter)
	var anim_players: Array = []
	if vfx_node is AnimationPlayer:
		anim_players.append(vfx_node)
	for child in vfx_node.find_children("*", "AnimationPlayer", true, false):
		if child is AnimationPlayer:
			anim_players.append(child)
	
	for ap in anim_players:
		if ap is AnimationPlayer:
			if anim_name != "" and ap.has_animation(anim_name):
				ap.play(anim_name)
			elif ap.has_animation("Muzzle"):
				ap.play("Muzzle")
			elif ap.get_animation_list().size() > 0:
				ap.play(ap.get_animation_list()[0])

	# Trigger all AnimationTrees if present
	if vfx_node is AnimationTree:
		vfx_node.active = true
	for child in vfx_node.find_children("*", "AnimationTree", true, false):
		if child is AnimationTree:
			child.active = true


func update_accuracy():
	pass

func _get_raycast_target(result: Dictionary) -> Node:
	var collider = result.get("collider")
	if collider == null:
		return null
	if collider is Area3D and not collider.is_in_group("player_hitbox"):
		var hitbox_zone: HitboxZone = collider.get_node_or_null("HitboxZone")
		if not hitbox_zone:
			hitbox_zone = collider.find_child("HitboxZone", true, false) as HitboxZone
		if hitbox_zone:
			return hitbox_zone.get_target() if hitbox_zone.has_method("get_target") else (hitbox_zone._enemy if hitbox_zone._enemy else (hitbox_zone.get("_anchalee") if hitbox_zone.get("_anchalee") else hitbox_zone.get("_merchant")))
	var node = collider
	while node and not node.has_method("take_hit"):
		node = node.get_parent()
	if node and (node is Merchant or ("Merchant" in node.name) or node.is_in_group("requires_hitbox")):
		return null
	return node

func _resolve_shotgun_hit_type(player: Node, target: Node, hit_pos: Vector3, blast_pellet_count: int) -> String:
	if not (self is ShotgunWaterGun) or not is_instance_valid(player):
		return ""
	var sg = self as ShotgunWaterGun
	var p_pos = player.global_position
	p_pos.y = 0.0
	var pc = _get_player_camera()
	var cam_pos = pc.global_position if pc else p_pos
	cam_pos.y = 0.0
	var h_pos = hit_pos
	h_pos.y = 0.0
	var min_dist = minf(p_pos.distance_to(h_pos), cam_pos.distance_to(h_pos))
	if is_instance_valid(target) and "global_position" in target:
		var t_pos = target.global_position
		t_pos.y = 0.0
		min_dist = minf(min_dist, minf(p_pos.distance_to(t_pos), cam_pos.distance_to(t_pos)))
	var eff_range = sg.get_effective_takedown_range(player)
	if min_dist <= eff_range:
		return "shotgun_takedown"
	if blast_pellet_count >= sg.special_knockdown_min_pellets:
		var max_special_range = sg.special_knockdown_max_range * sg.get_air_scale(sg.min_air_knockdown_range_multiplier)
		if sg.special_knockdown_max_range <= 0.0 or min_dist <= max_special_range:
			var is_focused: bool = ("focus_progress" in player and player.focus_progress >= 1.0) or ("focus_at_shot" in player and player.focus_at_shot >= 1.0)
			if is_focused or is_super_active:
				return "shotgun_takedown"
			return "shotgun_special_takedown"
	return ""

func _apply_damage_to_result(result: Dictionary, custom_damage: float = -1.0, is_center: bool = false, blast_pellet_count: int = 1) -> Dictionary:
	var result_data = { "is_crit": false, "is_weakpoint": false }
	var collider = result.get("collider")
	if collider == null:
		return result_data

	var head_mult: float = 1.2
	var body_mult: float = 1.0
	if self is ShotgunWaterGun:
		var sg = self as ShotgunWaterGun
		if is_center:
			head_mult = sg.center_pellet_head_multiplier
			body_mult = sg.center_pellet_body_multiplier
		else:
			head_mult = sg.outer_pellet_head_multiplier
			body_mult = sg.outer_pellet_body_multiplier

	var final_damage = custom_damage if custom_damage >= 0.0 else damage
	if is_partial_air_shot:
		final_damage *= 0.75
	if get_tree().root.has_node("GameManager") and GameManager.difficulty == GameManager.Difficulty.CASUAL:
		final_damage = final_damage * 1.25
	var tree := get_tree()
	var player = tree.get_first_node_in_group("player") if tree else null
	if player and player.has_method("get_damage_multiplier"):
		final_damage = final_damage * player.get_damage_multiplier()

	# Apply distance damage falloff for shotgun
	if self is ShotgunWaterGun:
		var sg = self as ShotgunWaterGun
		var ref_pos = spawn_point.global_position if spawn_point else global_position
		var shot_dist = ref_pos.distance_to(result.position)
		if shot_dist > sg.falloff_start_dist:
			var t = clampf((shot_dist - sg.falloff_start_dist) / maxf(sg.falloff_end_dist - sg.falloff_start_dist, 0.1), 0.0, 1.0)
			final_damage *= lerpf(1.0, sg.min_falloff_multiplier, t)

	# Determine hit direction for shotgun knockback
	var hit_dir_2d = Vector3.ZERO
	if self is ShotgunWaterGun and is_instance_valid(player):
		hit_dir_2d = (result.position - player.global_position)
		hit_dir_2d.y = 0.0
		hit_dir_2d = hit_dir_2d.normalized() if hit_dir_2d.length_squared() > 0.001 else -global_transform.basis.z

	# ✅ Case 1: Hit an Area3D (hitbox)
	if collider is Area3D and not collider.is_in_group("player_hitbox"):
		# Better: search for HitboxZone
		var hitbox_zone: HitboxZone = collider.get_node_or_null("HitboxZone")
		if not hitbox_zone:
			hitbox_zone = collider.find_child("HitboxZone", true, false) as HitboxZone
		
		if hitbox_zone:
			var target = hitbox_zone.get_target() if hitbox_zone.has_method("get_target") else (hitbox_zone._enemy if hitbox_zone._enemy else (hitbox_zone.get("_anchalee") if hitbox_zone.get("_anchalee") else hitbox_zone.get("_merchant")))
			var enemy = hitbox_zone._enemy
			
			if target:
				if target.has_method("request_full_hitboxes"):
					target.request_full_hitboxes()

				if enemy and get_tree().root.has_node("GameManager"):
					get_tree().root.get_node("GameManager").register_shot_hit()
				
				var was_already_dead: bool = false
				if "is_defeated" in target and target.is_defeated:
					was_already_dead = true
				if "is_takedown_defeat" in target and target.is_takedown_defeat:
					was_already_dead = true

				var effective_zone = hitbox_zone.zone_name
				if not (self is ShotgunWaterGun) and player and "aim_target_enemy" in player and player.aim_target_enemy == target and "aim_target_zone" in player and player.aim_target_zone != "":
					if effective_zone in ["body", "", "chest", "waist", "pelvis"]:
						effective_zone = player.aim_target_zone

				var hit_type = _resolve_shotgun_hit_type(player, target, result.position, blast_pellet_count)

				target.take_hit({
					"damage": final_damage,
					"hit_zone": effective_zone,
					"hit_type": hit_type,
					"hit_direction": hit_dir_2d,
					"position": result.position,
					"source": player,
					"head_multiplier": head_mult,
					"body_multiplier": body_mult,
					"is_center_pellet": is_center,
					"is_shotgun": (self is ShotgunWaterGun)
				})
				
				# Only trigger crit on the hit that delivered the lethal blow
				if not was_already_dead and ("last_hit_was_lethal" in target and target.last_hit_was_lethal):
					result_data["is_crit"] = true
				
				var entered_act1 = false
				if "last_hit_entered_act1" in target:
					entered_act1 = target.last_hit_entered_act1
				else:
					var zn = str(effective_zone).to_lower()
					entered_act1 = zn == "head" or zn == "weakpoint" or zn == "weak" or ("head" in zn) or ("weak" in zn) or ("foot" in zn) or ("feet" in zn) or ("leg" in zn)
				result_data["is_weakpoint"] = entered_act1
				
				# On confirmed weakpoint hit impact, trigger camera shake ONLY if mode is WEAKPOINT_ONLY
				# (If mode is ENABLED, shot fire already triggered camera shake on pull-trigger!)
				var pc = _get_player_camera()
				if pc and ("camera_shake_mode" in pc) and pc.camera_shake_mode == pc.CameraShakeMode.WEAKPOINT_ONLY:
					var zn_shake = str(effective_zone).to_lower()
					var is_weak_shake = zn_shake == "head" or zn_shake == "weakpoint" or zn_shake == "weak" or ("head" in zn_shake) or ("weak" in zn_shake) or ("foot" in zn_shake) or ("feet" in zn_shake) or ("leg" in zn_shake)
					if is_weak_shake and pc.has_method("trigger_weakpoint_shake"):
						pc.trigger_weakpoint_shake()
				return result_data

	# ✅ Fallback (direct hit)
	var node = collider
	while node and not node.has_method("take_hit"):
		node = node.get_parent()

	if node:
		# If this entity uses a dedicated Hitbox system (such as Merchant),
		# non-hitbox colliders (like buckets, accessories, or props) must NOT trigger a body hit.
		if node is Merchant or ("Merchant" in node.name) or node.is_in_group("requires_hitbox"):
			return result_data

		if get_tree().root.has_node("GameManager"):
			if not node.is_in_group("player") and not node.is_in_group("anchalee") and not ("Anchalee" in node.name):
				get_tree().root.get_node("GameManager").register_shot_hit()
				
		var was_already_dead: bool = false
		if "is_defeated" in node and node.is_defeated:
			was_already_dead = true
		if "is_takedown_defeat" in node and node.is_takedown_defeat:
			was_already_dead = true

		var fallback_zone = "body"
		if player and "aim_target_enemy" in player and player.aim_target_enemy == node and "aim_target_zone" in player and player.aim_target_zone != "":
			fallback_zone = player.aim_target_zone
		elif node is Node3D:
			var local_hit = (node as Node3D).to_local(result.position)
			if local_hit.y < 0.35:
				fallback_zone = "left_foot" if local_hit.x > 0.0 else "right_foot"
			elif local_hit.y < 0.85:
				fallback_zone = "left_leg" if local_hit.x > 0.0 else "right_leg"
			elif local_hit.y > 1.35:
				fallback_zone = "head"
			else:
				fallback_zone = "body"

		var fallback_hit_type = _resolve_shotgun_hit_type(player, node, result.position, blast_pellet_count)

		if node.has_method("request_full_hitboxes"):
			node.request_full_hitboxes()

		node.take_hit({
			"damage": final_damage,
			"hit_zone": fallback_zone,
			"hit_type": fallback_hit_type,
			"hit_direction": hit_dir_2d,
			"position": result.position,
			"source": player,
			"head_multiplier": head_mult,
			"body_multiplier": body_mult,
			"is_center_pellet": is_center,
			"is_shotgun": (self is ShotgunWaterGun)
		})
		if not was_already_dead and ("last_hit_was_lethal" in node and node.last_hit_was_lethal):
			result_data["is_crit"] = true
		if "last_hit_entered_act1" in node:
			result_data["is_weakpoint"] = node.last_hit_entered_act1
	return result_data

func pump_air():
	if is_super_active:
		return
	is_partial_air_shot = false

	var _old_air = air
	pump_air_gain = max_air / 5.0 # 5 pumps must fill to 100% air
	
	# Determine and play pump sound based on current air level before pumping
	if _old_air >= max_air:
		# Pumping the special transition from 100 to 120 air
		SoundManager.play_2d("watergun_pistol_reload_Superpump")
	else:
		# Pumping standard air from 0 to 100
		SoundManager.play_2d("watergun_pistol_reload")

	if air < max_air:
		air += pump_air_gain
		if air >= max_air:
			air = max_air
			# Just reached 100% air! Play notification chime
			SoundManager.play_2d("Superpump_Ready_FullAir")
	else:
		# Already at or above max_air, pumping goes toward super_threshold
		air += pump_air_gain
		if air >= super_threshold:
			if self is ShotgunWaterGun:
				air = max_air
				is_super_ready = false
				is_super_active = true
				super_timer = 30.0 # Charge shot stays ready until fired
			else:
				air = super_threshold
				is_super_ready = false
				is_super_active = true
				super_timer = 5.0 # Super pump last for 5.0 sec

	update_accuracy()

func reload_water(water_gain):
	if water_tank:
		water_tank.current_water += water_gain
		water_tank.current_water = clamp(water_tank.current_water, 0.0, water_tank.max_water)

func _get_player_ref() -> Node:
	if _cached_player_node and is_instance_valid(_cached_player_node):
		return _cached_player_node
	var tree := get_tree()
	if tree:
		_cached_player_node = tree.get_first_node_in_group("player")
		if _cached_player_node:
			return _cached_player_node
	var p: Node = self
	while p:
		if p.has_method("trigger_arm_recoil") or p.is_in_group("player") or p.name == "Player":
			_cached_player_node = p
			return _cached_player_node
		p = p.get_parent()
	return null

func _get_player_camera() -> Node:
	if camera and camera.has_method("add_recoil"):
		return camera
	if camera:
		var p: Node = camera
		while p:
			if p.has_method("add_recoil"):
				return p
			p = p.get_parent()
	var player_node = _get_player_ref()
	if player_node and ("camera" in player_node) and is_instance_valid(player_node.camera) and player_node.camera.has_method("add_recoil"):
		return player_node.camera
	var tree := get_tree()
	if tree:
		var cams = tree.get_nodes_in_group("player_camera")
		if cams.size() > 0:
			return cams[0]
	return null

func _check_weakpoint_aim() -> bool:
	if not camera:
		return false
	var tree := get_tree()
	if not tree:
		return false
	var player = tree.get_first_node_in_group("player")
	if player and "aim_target_zone" in player and player.aim_target_zone != "":
		var zn = str(player.aim_target_zone).to_lower()
		if "head" in zn or "weak" in zn or "foot" in zn or "feet" in zn or "leg" in zn:
			return true

	var pc = _get_player_camera()
	var cam_basis = pc.get_forward_aim_basis() if (pc and pc.has_method("get_forward_aim_basis")) else (camera.global_transform.basis if camera else global_transform.basis)
	var ray_origin: Vector3
	var ray_dir: Vector3
	if pc and ("camera" in pc) and pc.camera:
		var vp = pc.camera.get_viewport()
		var screen_size = vp.get_visible_rect().size if vp else Vector2(1280, 720)
		var screen_center = screen_size * 0.5
		var crosshair_speed = screen_size.y * 1.25
		var offset_pixels = Vector2(pc.aim_offset.x, pc.aim_offset.y) * crosshair_speed if ("aim_offset" in pc) else Vector2.ZERO
		var crosshair_center = screen_center + offset_pixels
		ray_origin = pc.camera.project_ray_origin(crosshair_center)
		ray_dir = pc.camera.project_ray_normal(crosshair_center)
	elif camera:
		ray_origin = camera.global_transform.origin
		ray_dir = -camera.global_transform.basis.z
	else:
		ray_origin = global_transform.origin
		ray_dir = -global_transform.basis.z

	var ray_start: Vector3 = ray_origin
	var cam_forward = -cam_basis.z
	var denom = ray_dir.dot(cam_forward)
	if denom > 0.0001:
		var hand_pos = global_transform.origin
		var hand_depth = (hand_pos - ray_origin).dot(cam_forward) + 0.05
		var t_plane = hand_depth / denom
		if t_plane > 0.0:
			ray_start = ray_origin + ray_dir * t_plane

	var to: Vector3 = ray_origin + ray_dir * 100.0
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(ray_start, to)
	query.collision_mask = 2 | 8192
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.hit_from_inside = true
	_update_player_exclude_cache()
	if not _cached_player_rids.is_empty():
		query.exclude = _cached_player_rids
		
	var result: Dictionary = space_state.intersect_ray(query)
	if result and result.has("collider") and is_instance_valid(result.collider):
		var col: Node = result.collider
		if col.has_meta("coarse_aim_proxy_owner"):
			var proxy_owner = col.get_meta("coarse_aim_proxy_owner")
			if is_instance_valid(proxy_owner):
				if proxy_owner.has_method("request_full_hitboxes"):
					proxy_owner.request_full_hitboxes()
				if proxy_owner is Node3D:
					var local_y: float = (proxy_owner as Node3D).to_local(result.position).y
					if local_y > 1.35 or local_y < 0.85:
						return true
		# Search up and down the collider node tree for HitboxZone
		var curr: Node = col
		while curr and curr != get_tree().root:
			if curr.has_node("HitboxZone"):
				var hz = curr.get_node("HitboxZone")
				if "zone_name" in hz:
					var zn = str(hz.zone_name).to_lower()
					if "head" in zn or "weak" in zn or "foot" in zn or "feet" in zn or "leg" in zn:
						return true
			if "zone_name" in curr:
				var zn = str(curr.zone_name).to_lower()
				if "head" in zn or "weak" in zn or "foot" in zn or "feet" in zn or "leg" in zn:
					return true
			for child in curr.get_children():
				if "zone_name" in child:
					var zn = str(child.zone_name).to_lower()
					if "head" in zn or "weak" in zn or "foot" in zn or "feet" in zn or "leg" in zn:
						return true
			curr = curr.get_parent()
	return false

func _update_player_exclude_cache() -> void:
	var tree := get_tree()
	if not tree:
		return
	var player = _get_player_ref()
	if player != _cached_player_node or _cached_player_rids.is_empty() or not is_instance_valid(_cached_player_node):
		_cached_player_node = player
		_cached_player_rids.clear()
		if player:
			var exclude_nodes: Array = []
			_add_collision_objects_recursive(player, exclude_nodes)
			_cached_player_rids = exclude_nodes

func _get_pooled_shot_vfx() -> Node:
	var i = _shot_vfx_pool.size() - 1
	while i >= 0:
		if not is_instance_valid(_shot_vfx_pool[i]):
			_shot_vfx_pool.remove_at(i)
		i -= 1

	for vfx in _shot_vfx_pool:
		if is_instance_valid(vfx) and not vfx.visible:
			return vfx

	if _shot_vfx_pool.size() >= maxi(max_vfx_pool_size, 1):
		_shot_pool_idx = _shot_pool_idx % _shot_vfx_pool.size()
		var reused = _shot_vfx_pool[_shot_pool_idx]
		_shot_pool_idx = (_shot_pool_idx + 1) % _shot_vfx_pool.size()
		return reused

	if shot_vfx_scene:
		var vfx = shot_vfx_scene.instantiate()
		var tree := get_tree()
		if tree and tree.current_scene:
			tree.current_scene.add_child(vfx)
			_shot_vfx_pool.append(vfx)
			return vfx
		else:
			vfx.queue_free()
	return null

func _get_pooled_muzzle_vfx() -> Node3D:
	var i = _muzzle_vfx_pool.size() - 1
	while i >= 0:
		if not is_instance_valid(_muzzle_vfx_pool[i]):
			_muzzle_vfx_pool.remove_at(i)
		i -= 1

	for vfx in _muzzle_vfx_pool:
		if is_instance_valid(vfx) and not vfx.visible:
			return vfx as Node3D

	if _muzzle_vfx_pool.size() >= maxi(max_vfx_pool_size, 1):
		_muzzle_pool_idx = _muzzle_pool_idx % _muzzle_vfx_pool.size()
		var reused = _muzzle_vfx_pool[_muzzle_pool_idx]
		_muzzle_pool_idx = (_muzzle_pool_idx + 1) % _muzzle_vfx_pool.size()
		return reused as Node3D

	if muzzle_vfx_scene:
		var vfx = muzzle_vfx_scene.instantiate() as Node3D
		var tree := get_tree()
		if tree and tree.current_scene:
			tree.current_scene.add_child(vfx)
			_muzzle_vfx_pool.append(vfx)
			return vfx
		else:
			vfx.queue_free()
	return null

func _get_pooled_hit_vfx() -> Node3D:
	var i = _hit_vfx_pool.size() - 1
	while i >= 0:
		if not is_instance_valid(_hit_vfx_pool[i]):
			_hit_vfx_pool.remove_at(i)
		i -= 1

	for vfx in _hit_vfx_pool:
		if is_instance_valid(vfx) and not vfx.visible:
			return vfx as Node3D

	if _hit_vfx_pool.size() >= maxi(max_vfx_pool_size, 1):
		_hit_pool_idx = _hit_pool_idx % _hit_vfx_pool.size()
		var reused = _hit_vfx_pool[_hit_pool_idx]
		_hit_pool_idx = (_hit_pool_idx + 1) % _hit_vfx_pool.size()
		return reused as Node3D

	if hit_vfx_scene:
		var vfx = hit_vfx_scene.instantiate() as Node3D
		if "auto_free_on_play" in vfx:
			vfx.auto_free_on_play = false
		var tree := get_tree()
		if tree and tree.current_scene:
			tree.current_scene.add_child(vfx)
			_hit_vfx_pool.append(vfx)
			return vfx
		else:
			vfx.queue_free()
	return null

func _draw_debug_raycast(start: Vector3, end: Vector3, is_hit: bool) -> void:
	var gm = get_tree().root.get_node_or_null("GameManager") if get_tree() and get_tree().root.has_node("GameManager") else null
	if not gm or not ("debug_visualize_raycast" in gm) or not gm.debug_visualize_raycast:
		return
		
	var tree := get_tree()
	if not tree or not tree.current_scene:
		return
		
	var debug_root = Node3D.new()
	debug_root.name = "DebugShotRay"
	tree.current_scene.add_child(debug_root)
	
	var distance = start.distance_to(end)
	if distance > 0.001:
		var line_mesh = CylinderMesh.new()
		line_mesh.top_radius = 0.015
		line_mesh.bottom_radius = 0.015
		line_mesh.height = distance
		
		var line_mat = StandardMaterial3D.new()
		line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line_mat.albedo_color = Color(1.0, 0.2, 0.2, 0.9) if is_hit else Color(1.0, 0.8, 0.1, 0.9)
		line_mesh.material = line_mat
		
		var line_instance = MeshInstance3D.new()
		line_instance.mesh = line_mesh
		line_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		debug_root.add_child(line_instance)
		
		line_instance.global_position = (start + end) * 0.5
		var dir = start.direction_to(end)
		if abs(dir.dot(Vector3.UP)) > 0.99:
			line_instance.look_at(end, Vector3.RIGHT)
		else:
			line_instance.look_at(end, Vector3.UP)
		line_instance.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))
	
	if is_hit:
		var sphere_mesh = SphereMesh.new()
		sphere_mesh.radius = 0.06
		sphere_mesh.height = 0.12
		var sphere_mat = StandardMaterial3D.new()
		sphere_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sphere_mat.albedo_color = Color(0.1, 1.0, 0.3, 1.0)
		sphere_mesh.material = sphere_mat
		
		var sphere_instance = MeshInstance3D.new()
		sphere_instance.mesh = sphere_mesh
		sphere_instance.global_position = end
		sphere_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		debug_root.add_child(sphere_instance)
		
	tree.create_timer(3.0, false).timeout.connect(func():
		if is_instance_valid(debug_root):
			debug_root.queue_free()
	)
