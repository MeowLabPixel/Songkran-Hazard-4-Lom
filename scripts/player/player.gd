class_name Player extends CharacterBody3D

@export_group("movement setting")
@export var movement_type_override: GameManager.MovementType = GameManager.MovementType.HYBRID_RETRO:
	set(val):
		movement_type_override = val
		if Engine.is_editor_hint() or is_node_ready():
			GameManager.movement_type = val
@export var walk_speed: float = 3.0
@export var walk_Back_speed: float = 2.0
@export var turn_speed: float = 180.0
@export var quick_turn_speed: float = 0.3 #in second
@export var quick_turn_cooldown_duration: float = 0.5 # cooldown in seconds before another quick turn
@export var run_speed: float = 4.0
@export var aim_bone: LookAtModifier3D
@export var aim_bone2: LookAtModifier3D
@export var max_tilt_angle: float = 6.0
@export var rotation_tilt_sensitivity: float = 2.0 # degrees of Z tilt per rad/sec of turn speed
@export var max_yaw_angle: float = 15.0
@export var rotation_yaw_sensitivity: float = 6.0 # degrees of Y yaw per rad/sec of turn speed
@export var invert_turn_lean: bool = false # Toggle to invert turning lean direction

@export_group("animation setting")
#@export var anim_player:AnimationPlayer
@export var walk_anim_speed: float = 1.2
@export var walk_back_anim_speed: float = 1.2
@export var walk_side_anim_speed: float = 1.2
@export var sprint_anim_speed: float = 2.0
@export var default_blend_time:= 0.5
@export var turn_anim_speed: float = 1.2
@export var turn_stop_anim_speed: float = 2.0
@export var turn_speed_scale_factor: float = 0.3  # how much faster each rad/s of turning adds
@export var anim: AnimationTree
var anim_playback = "parameters/Main/playback"
var _walk_markers: Array[float] = [0.5, 1.0]
var _turn_markers: Array[float] = [0.5, 1.0]
var _last_norm_pos: float = -1.0
var _turn_last_norm_pos: float = -1.0
var _last_step_time: int = 0
var _pending_stop_footstep: bool = false

func _get_footstep_markers(anim_player: AnimationPlayer, anim_name: String) -> Array[float]:
	var result: Array[float] = [0.5, 1.0]
	if not anim_player or not anim_player.has_animation(anim_name):
		return result
	var anim_res = anim_player.get_animation(anim_name)
	if not anim_res:
		return result
		
	var markers = anim_res.get_marker_names()
	if markers.size() > 0:
		var temp: Array[float] = []
		var length = anim_res.length
		if length <= 0.0:
			length = 1.0
		for m_name in markers:
			if "step" in String(m_name).to_lower():
				var t = anim_res.get_marker_time(m_name)
				temp.append(fmod(t / length, 1.0))
		if temp.size() > 0:
			temp.sort()
			result = temp
	return result

func trigger_shoulder_recoil(kick_z: float = 0.06, kick_pitch: float = 0.08) -> void:
	if skeleton:
		var lean_modifier = skeleton.get_node_or_null("SpineLeanModifier") as PlayerLeanModifier
		if lean_modifier and lean_modifier.has_method("trigger_shoulder_recoil"):
			lean_modifier.trigger_shoulder_recoil(kick_z, kick_pitch)

var is_shotgun_reload_queued: bool = false

func is_shotgun_fail_hud_fading() -> bool:
	var hud = get_tree().get_first_node_in_group("reload_qte_hud") as ReloadQteHud if get_tree() else null
	return hud != null and hud.visible and hud.resolved and hud.failed

func try_consume_shotgun_reload_queue() -> bool:
	if not is_shotgun_reload_queued:
		return false
	var gun = gun_controller.current_gun if gun_controller else null
	var is_shotgun = gun and (gun.gun_name == "Water shotgun" or gun_controller.current_gun_index == 1)
	if not is_shotgun or gun.is_super_active:
		is_shotgun_reload_queued = false
		return false
	if is_shotgun_fail_hud_fading():
		return false
	if gun.air >= gun.max_air and superpump_cooldown > 0.0:
		is_shotgun_reload_queued = false
		return false
	is_shotgun_reload_queued = false
	return true

@export_group("Foot IK")
@export var enable_foot_ik: bool = true
var _foot_ik: SimpleFootIK = null

@export_group("Data setting")
@export var MaxHP = 150
@export var hitboxF: Area3D
@export var hitboxB: Area3D
@export var stun_detect: Area3D
@export var pickup_detect: Area3D

var HP = MaxHP
var is_in_shop: bool = false
var takedown_target: Node = null
var takedown_prompt_label: Label = null
var nearby_merchant: Node = null
var hit_damage_already_applied: bool = false
var pending_die_after_hit: bool = false
var Hit_info = {
	"bullet": null,
	"location": null
}

#timer
#@onready var knockdown_timer: Timer = $Knockdown_timer
#
#@export_group("GUN setting")
#@export var Pistol: Gun
#@export var Shotgun: Gun
#@export var Rifle: Gun




#Die
@onready var die: CanvasLayer = $Camera/edgeSpringArm3D/rearSpringArm3D/Camera3D/Die
@onready var die_anim: AnimationPlayer = $Camera/edgeSpringArm3D/rearSpringArm3D/Camera3D/Die/AnimationPlayer

const GRAVITY = -9.81
var is_quick_turn: bool = false
var is_stunned: bool = false
var quick_turn_cooldown: float = 0.0
var is_aimming:bool = false
var aim_speed_multiplier: float = 1.0
var target_aim_speed_multiplier: float = 1.0
var focus_progress: float = 0.0
var focus_at_shot: float = 0.0
var aim_blocked_until_release: bool = false
var is_reload:bool = false
var superpump_cooldown: float = 0.0
var is_grab:bool = false
var is_knockdown:bool = false
var is_near_stunt:bool = false
var _last_grab_area: Area3D = null
var _last_grabber: Node = null

#gun
@export var gun_controller: GunController
@export var face_controller: PlayerFaceController

@export_group("Aim Settings")
@export var aim_head_focus_pitch_down: float = 0.4
var current_focus_pitch_weight: float = 0.0

@export_group("NPC Head Glance")
@export var enable_npc_head_glance: bool = true
@export var max_npc_glance_distance: float = 7.0
@export var npc_glance_exit_multiplier: float = 1.25
@export var npc_glance_fov_deg: float = 72.0
@export var npc_glance_max_angle_deg: float = 45.0
@export_range(0.0, 1.0, 0.05) var npc_glance_head_influence: float = 0.6
@export var head_turn_speed: float = 5.0
@export var glance_exit_speed: float = 3.5
@export var head_look_depth: float = 15.0
@export var npc_groups: Array[String] = ["Anchalee", "npc", "enemies"]
var current_npc_glance_pos: Vector3 = Vector3.ZERO
var active_glance_npc: Node3D = null
var current_head_influence: float = 0.25
var glance_recovery_cooldown: float = 0.0
var _was_in_action_state: bool = false

#var GunA = {
	#"name": "pistol",
	#"Gun" : Pistol
#}
#var GunB = {
	#"name": "shotgun",
	#"Gun" : Shotgun
#}
#var GunC = {
	#"name": "rifle",
	#"Gun" : Rifle
#}
#var Gun = [GunA,GunB,GunC]
#var curr_gun = Gun[0]
#var curr_gun_index = 0
var near_enemy_list = []

@export_group("Crosshair")
@export var crosshair_texture: Texture2D
@export var min_scale: float = 0.5
@export var max_scale: float = 2.0
@export var crosshair_color: Color = Color.WHITE

@export_group("UI & Footage Capture")
@export var show_gameplay_ui: bool = true:
	set(val):
		show_gameplay_ui = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.set_gameplay_ui_visible(val)
@export var show_player_stat_ui: bool = true:
	set(val):
		show_player_stat_ui = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_player_stat_ui = val
@export var show_reload_qte: bool = true:
	set(val):
		show_reload_qte = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_reload_qte = val
@export var show_grab_qte: bool = true:
	set(val):
		show_grab_qte = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_grab_qte = val
@export var show_die_screen: bool = true:
	set(val):
		show_die_screen = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_die_screen = val
@export var show_takedown_prompt: bool = true:
	set(val):
		show_takedown_prompt = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_takedown_prompt = val
@export var show_crosshair: bool = true:
	set(val):
		show_crosshair = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.show_crosshair = val
@export var look_at_player_camera: bool = false:
	set(val):
		look_at_player_camera = val
		if camera and camera.has_method("set_look_at_player"):
			camera.set_look_at_player(val)
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.look_at_player_camera = val
@export var debug_visualize_raycast: bool = false:
	set(val):
		debug_visualize_raycast = val
		if get_tree() and get_tree().root.has_node("GameManager"):
			GameManager.debug_visualize_raycast = val

func set_look_at_player_camera(val: bool) -> void:
	look_at_player_camera = val

func toggle_look_at_player_camera() -> void:
	set_look_at_player_camera(not look_at_player_camera)

func set_debug_visualize_raycast(val: bool) -> void:
	debug_visualize_raycast = val

func toggle_debug_visualize_raycast() -> void:
	set_debug_visualize_raycast(not debug_visualize_raycast)

@onready var camera: Node3D = $Camera
@onready var skeleton: Node3D = $"Re4Lom Base Rig/rig/Skeleton3D"
@onready var rig: Node3D = $"Re4Lom Base Rig/rig"
@onready var aim_target: Node3D = $Aim_target
var aim_target_head: Marker3D

@export var aim_visual_offset: Vector3 = Vector3(0.0, 0.25, 0.0)
@export var aim_horizontal_offset: float = 0.25 # Horizontal trim to center the gun arm onto crosshair
@export var aim_parallax_correction: float = 1.5 # Dynamically pulls the gun right when aiming left
@export var aim_depth_blend_time: float = 0.5 # Target duration (in seconds) for depth convergence and exit lerp transitions
var _current_convergence_offset: Vector3 = Vector3.ZERO
var _was_aiming_last_frame: bool = false
var _player_collision_rids: Array = []
var true_aim_position: Vector3 = Vector3.ZERO
var aim_target_zone: String = ""
var aim_target_enemy: Node = null
var aim_target_hitbox: Area3D = null
var _aim_debug_mesh: MeshInstance3D = null
var _aim_debug_marker: MeshInstance3D = null
var nav_agent: NavigationAgent3D = null
var player_obstacle: NavigationObstacle3D = null
var _statemachine: Node = null
var _head_lookat: LookAtModifier3D = null
var _lean_modifier: Node = null
var _cached_aim_ray_query: PhysicsRayQueryParameters3D = null
var _non_aim_ray_timer: float = 0.0
var _npc_glance_scan_timer: float = 0.0
var _stun_check_timer: float = 0.0
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_stun_in_shop: bool = false
var _last_stun_merchant: Node = null

const TILT_SPEED = 10.0
var last_y_rotation: float = 0.0
var angular_velocity: float = 0.0
var _smoothed_turn_speed: float = 0.0
var _smoothed_angular_velocity: float = 0.0
var _is_turning: bool = false
var _last_active_turn_state: String = ""
var _turn_direction: float = 0.0
var _return_direction: float = 0.0
var _last_active_scale: float = 1.0
var _last_speed_mult: float = 1.0
var _linger_speed_mult: float = 0.4
var _anim_time: float = 0.53
var _is_returning_to_neutral: bool = false
var _stop_timer: float = 0.0
var _peak_blend: float = 0.0
var _current_turn_anim_scale: float = 0.0
@onready var cross_hair: Control = $Camera/edgeSpringArm3D/rearSpringArm3D/Camera3D/Die/TextureRect
@onready var reload_timer: Timer = $Reload_timer

#const BULLET = preload("uid://csdtdj7sci5vk")
#@@onready var bullet_lo: Node3D = $"Re4Lom Base Rig/rig/Skeleton3D/Gun/MeshInstance3D/Node3D"

const SPEED = 5.0
const JUMP_VELOCITY = 4.5

func _ready() -> void:
	add_to_group("player")
	if get_tree().root.has_node("GameManager"):
		GameManager.show_gameplay_ui = show_gameplay_ui
		GameManager.show_player_stat_ui = show_player_stat_ui
		GameManager.show_reload_qte = show_reload_qte
		GameManager.show_grab_qte = show_grab_qte
		GameManager.show_die_screen = show_die_screen
		GameManager.show_takedown_prompt = show_takedown_prompt
		GameManager.show_crosshair = show_crosshair
		if "look_at_player_camera" in GameManager:
			look_at_player_camera = GameManager.look_at_player_camera
			if camera and camera.has_method("set_look_at_player"):
				camera.set_look_at_player(look_at_player_camera)
		if "debug_visualize_raycast" in GameManager:
			debug_visualize_raycast = GameManager.debug_visualize_raycast
	if not face_controller:
		face_controller = get_node_or_null("PlayerFaceController") as PlayerFaceController
	if MaxHP == null:
		MaxHP = 150
	if get_tree().root.has_node("GameManager") and GameManager.difficulty == GameManager.Difficulty.CASUAL:
		MaxHP = 210
	if HP == null:
		HP = MaxHP

	if not GameManager.movement_type_selected:
		GameManager.movement_type = movement_type_override
	
	# Adjust player movement speed and animation scale based on movement control type
	var speed_mult := 1.0
	match GameManager.movement_type:
		GameManager.MovementType.HYBRID_RETRO: # Type A
			speed_mult = 1.3
		GameManager.MovementType.MODERN:       # Type B
			speed_mult = 1.0
		GameManager.MovementType.TANK:         # Type C
			speed_mult = 1.5

	if walk_speed == null: walk_speed = 3.0
	if walk_Back_speed == null: walk_Back_speed = 2.5
	if run_speed == null: run_speed = 4.0
	if walk_anim_speed == null: walk_anim_speed = 1.2
	if walk_back_anim_speed == null: walk_back_anim_speed = 1.2
	if walk_side_anim_speed == null: walk_side_anim_speed = 1.2
	if sprint_anim_speed == null: sprint_anim_speed = 1.6

	walk_speed *= speed_mult
	walk_Back_speed *= speed_mult
	run_speed *= speed_mult
	
	walk_anim_speed *= speed_mult
	walk_back_anim_speed *= speed_mult
	walk_side_anim_speed *= speed_mult
	sprint_anim_speed *= speed_mult

	if anim:
		anim.active = true
		var anim_player = anim.get_node_or_null(anim.anim_player) as AnimationPlayer
		if anim_player:
			_walk_markers = _get_footstep_markers(anim_player, "walk/walk_fw")
			_turn_markers = _get_footstep_markers(anim_player, "walk/walk_side")
	add_to_group("player")
	
	# Start playing ambient/non-combat music when entering the world scene
	SoundManager.play_music_non_combat()
	
	# Defer animation start to allow Godot to finish skeleton bone binding
	get_tree().create_timer(0.1).timeout.connect(func():
		if is_instance_valid(self) and anim:
			var pb = anim.get(anim_playback)
			if pb:
				pb.start("Idle")
				
				# Call set_gun_anim to update sub-state conditions after snapping to Idle
				var idle_state = get_node_or_null("Statemachine/Idle")
				if idle_state and idle_state.has_method("set_gun_anim"):
					idle_state.set_gun_anim()
	)
	
	# Enable collision mask for Layer 3 (Enemies) so the player physically collides with enemies
	set_collision_mask_value(3, true)
	
	# Attach scale fix programmatically to player Area3D nodes to prevent Jolt Physics warnings
	var scale_fix_script = load("res://scripts/enemy/hitbox_scale_fix.gd")
	for path in [
		"Re4Lom Base Rig/rig/Skeleton3D/PlayerTakedownHitBox/TakedownHitbox",
		"Re4Lom Base Rig/rig/Skeleton3D/spine02/Stunned detect2",
		"Re4Lom Base Rig/rig/Skeleton3D/spine02/Pickup2",
		"Re4Lom Base Rig/rig/Skeleton3D/FriendArea",
		"Re4Lom Base Rig/rig/Skeleton3D/FriendNearArea"
	]:
		var node = get_node_or_null(path)
		if node and node is Area3D:
			node.set_script(scale_fix_script)
			node.set_physics_process(true)
	# Configure FriendNearArea collision mask to detect Anchalee (layer 5, value 16)
	var near_area = get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/FriendNearArea")
	if near_area:
		near_area.collision_mask = 15 | 16
	
	# Add a NavigationObstacle3D to Hitbox_F2 (hitboxF) so that the follower/zombies avoid the player's physical space
	if hitboxF:
		player_obstacle = NavigationObstacle3D.new()
		player_obstacle.name = "PlayerAvoidanceObstacle"
		player_obstacle.radius = 0.5
		player_obstacle.avoidance_enabled = true
		hitboxF.add_child(player_obstacle)

	nav_agent = get_node_or_null("NavigationAgent3D")
	var td_hitbox = get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/PlayerTakedownHitBox/TakedownHitbox")
	if td_hitbox:
		td_hitbox.collision_mask = 8198 # Detect enemy hitboxes & CharacterBody3D (layers 2, 3 & 14)
		td_hitbox.collision_layer = 0 # No layer needed for detection
	
	pickup_detect.area_entered.connect(pickup_detect_area)

	if not gun_controller:
		gun_controller = find_child("GunController", true, false) as GunController

	# Cache all player collision object RIDs so raycasts exclude them with zero runtime overhead
	_player_collision_rids.clear()
	_player_collision_rids.append(get_rid())
	for node in find_children("*", "CollisionObject3D", true, false):
		if node is CollisionObject3D:
			_player_collision_rids.append(node.get_rid())
	_statemachine = get_node_or_null("Statemachine")
	_cached_aim_ray_query = PhysicsRayQueryParameters3D.new()
	_cached_aim_ray_query.collision_mask = 1 | 2 | 8192
	_cached_aim_ray_query.collide_with_areas = true
	_cached_aim_ray_query.collide_with_bodies = true
	_cached_aim_ray_query.hit_from_inside = true
	_cached_aim_ray_query.exclude = _player_collision_rids

	# Reference physical takedown prompt UI in player_stat_hud
	var hud = get_tree().get_first_node_in_group("player_ui") as PlayerStatHUD
	if hud and hud.takedown_prompt_label:
		takedown_prompt_label = hud.takedown_prompt_label
	else:
		takedown_prompt_label = find_child("TakedownPrompt", true, false) as Label
	if takedown_prompt_label:
		var lang = "en"
		if get_tree().root.has_node("GameManager"):
			lang = GameManager.selected_language
		if lang == "th":
			takedown_prompt_label.text = "กด E ปะแป้ง"
		else:
			takedown_prompt_label.text = "[E] Takedown"
		takedown_prompt_label.visible = false

	# Connect player hitbox zone signals (Grabbed/Attacked) to handlers
	_connect_player_hitboxes()

	# Connect restart/exit buttons
	var btn_restart = get_node_or_null("Camera/edgeSpringArm3D/rearSpringArm3D/Camera3D/Die/ButtonsContainer/RestartButton")
	if btn_restart:
		btn_restart.pressed.connect(_on_restart_pressed)
	var btn_exit = get_node_or_null("Camera/edgeSpringArm3D/rearSpringArm3D/Camera3D/Die/ButtonsContainer/ExitButton")
	if btn_exit:
		btn_exit.pressed.connect(_on_exit_pressed)

	if cross_hair:
		cross_hair.visible = false
		cross_hair.scale = Vector2.ONE
		cross_hair.size = Vector2(512, 512)
		cross_hair.pivot_offset = Vector2(256, 256)
		cross_hair.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
		
	last_y_rotation = atan2(global_transform.basis.z.x, global_transform.basis.z.z)
	if skeleton:
		skeleton.rotation = Vector3.ZERO
		var lean_modifier = preload("res://scripts/player/player_lean_modifier.gd").new()
		lean_modifier.name = "SpineLeanModifier"
		skeleton.add_child(lean_modifier)
		_lean_modifier = lean_modifier
		if enable_foot_ik:
			_foot_ik = SimpleFootIK.new()
			_foot_ik.name = "SimpleFootIK"
			_foot_ik.enable_pelvis_offset = true
			_foot_ik.knee_symmetry_strength = 0.6
			_foot_ik.knee_counter_bias = 0.06
			_foot_ik.toe_out_deg = 8.0
			add_child(_foot_ik)
			_foot_ik.setup(self, skeleton)
		
		# Create a separate aim target for the head so it doesn't drop down during sprint/lean
		var head_lookat = skeleton.get_node_or_null("HeadLookAt")
		_head_lookat = head_lookat as LookAtModifier3D
		if head_lookat:
			aim_target_head = Marker3D.new()
			aim_target_head.name = "Aim_target_head"
			aim_target_head.position = Vector3(0, 1.6, -15.0) # Pre-position forward to avoid startup head-jerk!
			skeleton.add_child(aim_target_head) # Parent to skeleton so rig turning inertia doesn't snap it!
			head_lookat.target_node = head_lookat.get_path_to(aim_target_head)
			# Enable secondary rotation so the head can twist left/right to look at the crosshair
			head_lookat.use_secondary_rotation = true
			head_lookat.use_angle_limitation = true
			# Don't set symmetry_limitation — preserve original asymmetric pitch limits from the scene
			head_lookat.secondary_positive_limit_angle = deg_to_rad(npc_glance_max_angle_deg)
			head_lookat.secondary_negative_limit_angle = deg_to_rad(npc_glance_max_angle_deg)
			head_lookat.secondary_positive_damp_threshold = 0.7
			head_lookat.secondary_negative_damp_threshold = 0.7
			
		# Enable secondary rotation so the spine can twist left/right to aim!
		if aim_bone:
			aim_bone.use_secondary_rotation = true
			aim_bone.secondary_positive_limit_angle = PI
			aim_bone.secondary_negative_limit_angle = PI
		if aim_bone2:
			aim_bone2.use_secondary_rotation = true
			aim_bone2.secondary_positive_limit_angle = PI
			aim_bone2.secondary_negative_limit_angle = PI
			
	if rig:
		rig.rotation = Vector3.ZERO
	_setup_idle_turn_blending()
	if gun_controller:
		gun_controller.gun_switched.connect(_on_gun_switched)
		if gun_controller.current_gun:
			_on_gun_switched(gun_controller.current_gun, gun_controller.current_gun_index)
		
var current_aim_influence: float = 0.25

func _process(delta: float) -> void:
	# Cap delta to 50ms (20 FPS minimum) to prevent extreme OS hitch / window stall / debugger pause anomalies
	delta = minf(delta, 0.05)

	sync_gun_animation_state()
	if is_in_shop:
		is_aimming = false
		if cross_hair:
			cross_hair.hide()

	if superpump_cooldown > 0.0:
		superpump_cooldown -= delta
	if glance_recovery_cooldown > 0.0:
		glance_recovery_cooldown -= delta
		
	# Track action state transitions to trigger recovery cooldown when returning to Idle/locomotion
	if not is_instance_valid(_statemachine):
		_statemachine = get_node_or_null("Statemachine")
	var current_sm = _statemachine
	var current_state_name = current_sm.current_state.name if (current_sm and current_sm.current_state) else ""
	var is_cam_action = camera and camera.has_method("is_action_camera_active") and camera.is_action_camera_active()
	var is_in_action = is_aimming or is_grab or is_quick_turn or is_cam_action or (current_state_name != "" and current_state_name not in ["Idle", "Run", "Walk", "Sprint"])
	if is_in_action:
		_was_in_action_state = true
		glance_recovery_cooldown = 0.8
	elif _was_in_action_state:
		_was_in_action_state = false
		glance_recovery_cooldown = 0.8
		
	update_crosshair_accuracy(delta)
	
	if cross_hair and camera:
		var screen_size = get_viewport().get_visible_rect().size
		var center = screen_size / 2.0
		
		# Scale the crosshair speed uniformly based on screen height (prevents stretching on wide monitors)
		var crosshair_speed = screen_size.y * 1.25
		var offset_pixels = Vector2(camera.aim_offset.x, camera.aim_offset.y) * crosshair_speed
		
		cross_hair.position = center - (cross_hair.size / 2.0) + offset_pixels
		
		if is_aimming:
			cross_hair.show()
		else:
			cross_hair.hide()
	
	# Smoothly blend the aiming influence for spine/chest bones
	var target_influence = 1.0 if is_aimming else 0.0
	if is_quick_turn:
		target_influence = 0.0
		
	if not is_aimming:
		target_aim_speed_multiplier = 1.0
	aim_speed_multiplier = lerpf(aim_speed_multiplier, target_aim_speed_multiplier, clampf(1.0 - exp(-25.0 * delta), 0.0, 1.0))
	var aim_blend_speed = (35.0 * aim_speed_multiplier) if is_aimming else 15.0
	current_aim_influence = lerpf(current_aim_influence, target_influence, clampf(1.0 - exp(-aim_blend_speed * delta), 0.0, 1.0))
	current_aim_influence = clampf(current_aim_influence, 0.0, 1.0)
	if anim and aim_speed_multiplier > 1.0 and is_aimming:
		var pb = anim.get(anim_playback)
		if pb and pb.has_method("get_current_node") and pb.get_current_node() != "Aim":
			anim.advance(delta * (aim_speed_multiplier - 1.0))
	
	# Determine head glance influence:
	# 1.0 when Aiming
	# 0.8 to 1.0 when Glancing at active NPC target (based on movement)
	# 0.0 during Action States (Grab, Win/Fail, Get Hit, Takedown, Quick Turn, Action Camera, or default Idle without NPC)
	var glance_inf = 1.0
	if active_glance_npc:
		var sm = _statemachine
		var is_sprint_state = sm and sm.current_state and sm.current_state.name == "Sprint"
		if is_sprint_state:
			glance_inf = 0.8
		elif Motion.input_dir != Vector2.ZERO:
			glance_inf = 0.9
		else:
			glance_inf = 1.0

	var target_head_inf: float = 0.0
	if is_aimming:
		target_head_inf = 1.0
	elif active_glance_npc and glance_recovery_cooldown <= 0.0 and not is_grab and not is_quick_turn and not is_cam_action:
		target_head_inf = glance_inf
	elif GameManager.movement_type == GameManager.MovementType.TANK and not is_grab and not is_cam_action:
		target_head_inf = 0.0 if is_quick_turn else 1.0
	else:
		target_head_inf = 0.0

	# Asymmetrical blending: brisk entry (10.0), smooth and gentle exit (glance_exit_speed or 12.0 for quickturn)
	# Uses exponential decay with clamping to prevent Euler overshoots during low FPS / pause hitches
	var inf_blend_speed = 10.0 if target_head_inf > current_head_influence else (12.0 if is_quick_turn else glance_exit_speed)
	current_head_influence = lerpf(current_head_influence, target_head_inf, clampf(1.0 - exp(-inf_blend_speed * delta), 0.0, 1.0))
	current_head_influence = clampf(current_head_influence, 0.0, 1.0)
	
	if aim_bone:
		aim_bone.influence = clampf(current_aim_influence, 0.0, 1.0)
	if aim_bone2:
		aim_bone2.influence = clampf(current_aim_influence, 0.0, 1.0)
	_update_skeleton_tilt(delta)
		
	if skeleton:
		if not is_instance_valid(_head_lookat):
			_head_lookat = skeleton.get_node_or_null("HeadLookAt") as LookAtModifier3D
		var head_lookat = _head_lookat
		if head_lookat:
			# Ensure horizontal twisting is always on so the head can lead turns!
			head_lookat.use_secondary_rotation = true
			head_lookat.use_angle_limitation = true
			# Smoothly expand secondary horizontal rotation limits when aiming so crosshair tracking is unconstrained
			var glance_limit = deg_to_rad(npc_glance_max_angle_deg)
			var current_secondary_limit = lerpf(glance_limit, PI, current_focus_pitch_weight)
			head_lookat.secondary_positive_limit_angle = current_secondary_limit
			head_lookat.secondary_negative_limit_angle = current_secondary_limit
			# Smooth head look IK influence across all movement modes and transitions
			head_lookat.influence = current_head_influence
			
		if not is_instance_valid(_lean_modifier):
			_lean_modifier = skeleton.get_node_or_null("SpineLeanModifier")
		var lean_modifier = _lean_modifier
		if lean_modifier:
			lean_modifier.current_velocity = velocity
			var sm = _statemachine
			var is_reloading = sm and sm.current_state and sm.current_state.name == "Reload"
			
			lean_modifier.is_grab = is_grab
			lean_modifier.is_action_state = is_in_action
			
			if is_reloading:
				lean_modifier.input_dir = Vector2.ZERO
				lean_modifier.is_sprinting = false
				lean_modifier.is_aiming = false
				lean_modifier.is_reloading = true
				lean_modifier.is_rotating_in_place = false
				lean_modifier.rotating_in_place_speed = 0.0
			else:
				lean_modifier.is_reloading = false
				lean_modifier.input_dir = Motion.input_dir
				
				var is_sprinting = false
				if sm and sm.current_state and sm.current_state.name == "Sprint":
					is_sprinting = true
				lean_modifier.is_sprinting = is_sprinting
				lean_modifier.is_aiming = is_aimming
				lean_modifier.is_rotating_in_place = (
					Motion.input_dir == Vector2.ZERO 
					and _is_turning 
					and not is_grab
				)
				lean_modifier.rotating_in_place_speed = abs(_current_turn_anim_scale)
				lean_modifier.angular_velocity = _smoothed_angular_velocity
				lean_modifier.invert_turn_lean = invert_turn_lean
				lean_modifier.is_quick_turn = is_quick_turn

			# Decelerate physical velocity smoothly during action states to eliminate residual movement jumps on exit
			if is_in_action and Motion.input_dir == Vector2.ZERO:
				velocity = velocity.lerp(Vector3.ZERO, clampf(1.0 - exp(-12.0 * delta), 0.0, 1.0))

			# Dynamic velocity-based animation timescale (scaled by directional target speed)
			if anim and Motion.input_dir != Vector2.ZERO and not is_aimming:
				var horiz_speed = Vector3(velocity.x, 0.0, velocity.z).length()
				var active_dir_speed = walk_speed
				if Motion.input_dir.y > 0.0 or (Motion.input_dir.y == 0.0 and Motion.input_dir.x != 0.0):
					active_dir_speed = walk_Back_speed
				var dynamic_ts = clampf(1.2 * (horiz_speed / maxf(active_dir_speed, 0.1)), 0.2, 3.0)
				anim.set("parameters/Main/Run/Pis/TimeScale/scale", dynamic_ts)
				anim.set("parameters/Main/Run/Shot/TimeScale/scale", dynamic_ts)

	_update_aim_target(delta)
	_update_idle_turn_blend(delta)
	check_if_near_stun(delta)

func _update_aim_target(delta: float) -> void:
	if aim_target and camera and camera.targetref:
		var is_cam_looking_at_player = camera.has_method("is_look_at_player") and camera.is_look_at_player()
		var cam_basis = camera.get_forward_aim_basis() if camera.has_method("get_forward_aim_basis") else camera.global_transform.basis

		# Project the UI crosshair into 3D space so gun and head point EXACTLY at it!
		var screen_size = get_viewport().get_visible_rect().size
		var screen_center = screen_size / 2.0
		var crosshair_speed = screen_size.y * 1.25
		var offset_pixels = Vector2(camera.aim_offset.x, camera.aim_offset.y) * crosshair_speed
		var crosshair_center = screen_center + offset_pixels
		
		var ray_origin: Vector3
		var ray_dir: Vector3
		var visual_target: Vector3
		var visual_distance: float = camera.global_position.distance_to(camera.targetref.global_position) if (camera and is_instance_valid(camera.targetref)) else 4.5
		var effective_aim_dir: Vector3 = -cam_basis.z
		
		var gun_spawn: Vector3 = Vector3.ZERO
		if gun_controller and gun_controller.current_gun and gun_controller.current_gun.spawn_point:
			gun_spawn = gun_controller.current_gun.spawn_point.global_transform.origin
		if gun_spawn == Vector3.ZERO:
			gun_spawn = to_global(Vector3(0.0, 1.4, 0.0))

		if not is_cam_looking_at_player and camera.camera:
			visual_target = camera.camera.project_position(crosshair_center, visual_distance)
			ray_origin = camera.camera.project_ray_origin(crosshair_center)
			ray_dir = camera.camera.project_ray_normal(crosshair_center)
		else:
			var fov_deg = camera.camera.fov if (camera and camera.camera) else 65.0
			var half_h = tan(deg_to_rad(fov_deg) * 0.5)
			var ndc_x = (crosshair_center.x - screen_center.x) / (screen_size.y * 0.5)
			var ndc_y = (crosshair_center.y - screen_center.y) / (screen_size.y * 0.5)
			var local_dir = Vector3(ndc_x * half_h, -ndc_y * half_h, -1.0).normalized()
			ray_dir = (cam_basis * local_dir).normalized()
			ray_origin = gun_spawn
			visual_target = ray_origin + ray_dir * 15.0

		var projected_target = ray_origin + ray_dir * 1000.0

		# Advance raycast origin along camera sightline to the player hand (0.05m in front of hand / where player holds the gun)
		var ray_cast_start = ray_origin
		var cam_forward = -cam_basis.z
		var denom = ray_dir.dot(cam_forward)
		if denom > 0.0001:
			var hand_pos = gun_controller.current_gun.global_transform.origin if (gun_controller and gun_controller.current_gun) else (global_position + Vector3(0.25, 1.25, -0.2))
			var hand_depth = (hand_pos - ray_origin).dot(cam_forward) + 0.05
			var t_plane = hand_depth / denom
			if t_plane > 0.0:
				ray_cast_start = ray_origin + ray_dir * t_plane

		var raw_target_pos = projected_target
		var target_zone: String = ""
		var target_enemy: Node = null
		var target_hitbox: Area3D = null

		var should_raycast := is_aimming or (_was_aiming_last_frame != is_aimming)
		if not should_raycast:
			_non_aim_ray_timer -= delta
			if _non_aim_ray_timer <= 0.0:
				_non_aim_ray_timer = 0.10
				should_raycast = true

		if should_raycast:
			var space_state = get_world_3d().direct_space_state
			if not _cached_aim_ray_query:
				_cached_aim_ray_query = PhysicsRayQueryParameters3D.new()
				_cached_aim_ray_query.collision_mask = 1 | 2 | 8192
				_cached_aim_ray_query.collide_with_areas = true
				_cached_aim_ray_query.collide_with_bodies = true
				_cached_aim_ray_query.hit_from_inside = true
				_cached_aim_ray_query.exclude = _player_collision_rids
			_cached_aim_ray_query.from = ray_cast_start
			_cached_aim_ray_query.to = ray_cast_start + ray_dir * 1000.0
			var result = space_state.intersect_ray(_cached_aim_ray_query)
			if result:
				raw_target_pos = result.position
				var col = result.get("collider")
				if col is Area3D:
					target_hitbox = col
					if col.has_meta("coarse_aim_proxy_owner"):
						var proxy_owner = col.get_meta("coarse_aim_proxy_owner")
						if is_instance_valid(proxy_owner):
							target_enemy = proxy_owner
					else:
						var hz = col.get_node_or_null("HitboxZone") as HitboxZone
						if hz:
							target_zone = hz.zone_name
							target_enemy = hz.get_target() if hz.has_method("get_target") else (hz._enemy if hz._enemy else hz.get("_anchalee"))
				elif col is Node:
					var candidate: Node = col
					while candidate and not candidate.has_method("request_full_hitboxes") and not (candidate is CharacterBody3D and candidate.has_method("take_hit")):
						candidate = candidate.get_parent()
					if candidate:
						target_enemy = candidate
			true_aim_position = raw_target_pos
			aim_target_zone = target_zone
			aim_target_enemy = target_enemy
			aim_target_hitbox = target_hitbox
			if target_enemy and target_enemy.has_method("request_full_hitboxes"):
				target_enemy.request_full_hitboxes()
		else:
			raw_target_pos = true_aim_position if true_aim_position != Vector3.ZERO else projected_target

		var spine_pos = global_position + Vector3(0.0, 1.3, 0.0)
		var depth_lerp_rate = 3.0 / aim_depth_blend_time if aim_depth_blend_time > 0.001 else 50.0

		if is_aimming:
			var aim_ray_dir = ray_dir if ray_dir != Vector3.ZERO else -cam_basis.z

			# Depth convergence: calculate desired direction from gun muzzle to target hit
			var conv_target = raw_target_pos
			# Prevent extreme convergence angles only when pressed directly against a surface (< 0.2m from muzzle)
			if gun_spawn.distance_to(conv_target) < 0.2:
				conv_target = gun_spawn + aim_ray_dir * 0.2
			var raw_shot_dir = (conv_target - gun_spawn).normalized()
			var target_convergence_offset = raw_shot_dir - aim_ray_dir
			# Clamp maximum convergence angle to ~10.4 degrees (limit length ~0.18)
			# This allows close zombie head convergence while strictly preventing wild angle snaps at point-blank
			target_convergence_offset = target_convergence_offset.limit_length(0.18)

			# Smoothly lerp the convergence delta across depth transitions (sweeps smoothly over aim_depth_blend_time, zero snapping!)
			_current_convergence_offset = _current_convergence_offset.lerp(target_convergence_offset, clampf(1.0 - exp(-depth_lerp_rate * delta), 0.0, 1.0))

			effective_aim_dir = (aim_ray_dir + _current_convergence_offset).normalized()

			# Build an orthogonal coordinate frame aligned to the smooth effective aim direction
			var aim_right = effective_aim_dir.cross(Vector3.UP).normalized()
			if aim_right.length_squared() < 0.001:
				aim_right = cam_basis.x
			var aim_up = aim_right.cross(effective_aim_dir).normalized()

			# Shift target perpendicular to the aim direction to compensate for right arm posture
			var total_offset = aim_visual_offset
			total_offset.x += aim_horizontal_offset
				
			var visual_shift = aim_right * total_offset.x + aim_up * total_offset.y
			var target_pos = spine_pos + effective_aim_dir * visual_distance + visual_shift
			aim_target.global_position = target_pos
		else:
			# When exiting aim, safely lerp the convergence delta back to zero over aim_depth_blend_time
			_current_convergence_offset = _current_convergence_offset.lerp(Vector3.ZERO, clampf(1.0 - exp(-depth_lerp_rate * delta), 0.0, 1.0))
			effective_aim_dir = ((-cam_basis.z) + _current_convergence_offset).normalized()
			true_aim_position = raw_target_pos
			
			# Smoothly lerp aim_target back to the rest reference position over aim_depth_blend_time instead of suddenly snapping
			var rest_target = camera.targetref.global_position if (camera and is_instance_valid(camera.targetref)) else spine_pos + (-cam_basis.z) * visual_distance
			if is_cam_looking_at_player:
				rest_target = spine_pos + (-cam_basis.z) * visual_distance
			aim_target.global_position = aim_target.global_position.lerp(rest_target, clampf(1.0 - exp(-depth_lerp_rate * delta), 0.0, 1.0))

		_was_aiming_last_frame = is_aimming
			
		if aim_target_head:
			if GameManager.movement_type == GameManager.MovementType.TANK and not is_aimming and not is_grab:
				# Tank Control look-around head rotation based on mouse
				var head_origin_global = skeleton.global_position + Vector3(0, 1.6, 0) if skeleton else global_position + Vector3(0, 1.6, 0)
				var pitch = -camera.tank_look_around.y
				var yaw = -camera.tank_look_around.x
				var local_look_dir = Vector3(0, 0, -1.0).rotated(Vector3(1, 0, 0), pitch).rotated(Vector3(0, 1, 0), yaw)
				var world_look_dir = global_transform.basis * local_look_dir
				var fixed_depth_global = head_origin_global + world_look_dir * head_look_depth
				var target_local = skeleton.to_local(fixed_depth_global) if skeleton else to_local(fixed_depth_global)
				if absf(target_local.x) < 0.001:
					target_local.x = 0.001
				aim_target_head.position = aim_target_head.position.lerp(target_local, clampf(1.0 - exp(-15.0 * delta), 0.0, 1.0))
			else:
				# Calculate default forward target (centered shoulder offset with turning lead)
				var default_forward_target: Vector3
				if camera and is_instance_valid(camera.targetref) and not is_cam_looking_at_player:
					var default_forward = camera.targetref.global_position
					var default_player_local = to_local(default_forward)
					default_player_local.x = 0.0
					default_player_local.x -= angular_velocity * 0.75
					default_forward_target = to_global(default_player_local)
				else:
					var default_player_local = Vector3(0.0, 1.6, -15.0)
					default_player_local.x -= angular_velocity * 0.75
					default_forward_target = to_global(default_player_local)

				# Determine glance target (raw NPC position or default forward — native LookAtModifier3D handles angle limit)
				var raw_npc_pos = _find_nearby_npc_target(delta)
				var destination_target_global = raw_npc_pos if raw_npc_pos != Vector3.ZERO else default_forward_target
				
				# Smoothly update glance tracking position: active turn when looking at NPC, gentle exit when returning to forward facing
				if current_npc_glance_pos == Vector3.ZERO:
					current_npc_glance_pos = default_forward_target
				elif not is_aimming:
					var current_target_turn_speed = head_turn_speed if raw_npc_pos != Vector3.ZERO else glance_exit_speed
					current_npc_glance_pos = current_npc_glance_pos.lerp(destination_target_global, clampf(1.0 - exp(-current_target_turn_speed * delta), 0.0, 1.0))
				
				# Smoothly blend focus weight when entering or exiting aim state
				var target_focus_weight = 1.0 if is_aimming else 0.0
				var focus_speed = 10.0 if is_aimming else 6.0
				current_focus_pitch_weight = lerpf(current_focus_pitch_weight, target_focus_weight, clampf(1.0 - exp(-focus_speed * delta), 0.0, 1.0))
				current_focus_pitch_weight = clampf(current_focus_pitch_weight, 0.0, 1.0)
				
				# Compute head origin before target selection so we can lock glance Y height
				var head_origin_global = skeleton.global_position + Vector3(0, 1.6, 0) if skeleton else global_position + Vector3(0, 1.6, 0)
				
				# Target selection: immediate crosshair when aiming, smooth glance when not aiming
				var ideal_target_global: Vector3
				if is_aimming:
					current_npc_glance_pos = Vector3.ZERO # Reset so glance resumes naturally on release
					ideal_target_global = spine_pos + effective_aim_dir * visual_distance
				else:
					ideal_target_global = current_npc_glance_pos
					# Lock vertical to player head height during NPC glance so head only rotates horizontally
					ideal_target_global.y = head_origin_global.y
				
				# Project to fixed depth to eliminate distance distortions
				var aim_vec = ideal_target_global - head_origin_global
				var aim_dir = -global_transform.basis.z if aim_vec.length_squared() < 0.0001 else aim_vec.normalized()
				var fixed_depth_global = head_origin_global + aim_dir * head_look_depth
				
				# Convert to skeleton local space
				var target_local = skeleton.to_local(fixed_depth_global) if skeleton else to_local(fixed_depth_global)
				if absf(target_local.x) < 0.001:
					target_local.x = 0.001
				
				if current_focus_pitch_weight > 0.001:
					var focus_pitch_offset = lerpf(0.0, aim_head_focus_pitch_down, current_focus_pitch_weight)
					var dynamic_y_offset = (0.75 * current_focus_pitch_weight) + focus_pitch_offset
					target_local.y -= dynamic_y_offset
				
				# Single consistent-speed head turn with exponential decay to completely prevent Euler overshoot oscillation on lag/hitches
				var turn_speed = lerpf(head_turn_speed, 24.0, current_focus_pitch_weight)
				aim_target_head.position = aim_target_head.position.lerp(target_local, clampf(1.0 - exp(-turn_speed * delta), 0.0, 1.0))

		var laser_start: Vector3 = ray_origin
		if gun_controller and gun_controller.current_gun and gun_controller.current_gun.spawn_point:
			laser_start = gun_controller.current_gun.spawn_point.global_transform.origin
		_update_aim_debug_visualizer(laser_start, true_aim_position, is_aimming)
	else:
		_update_aim_debug_visualizer(Vector3.ZERO, Vector3.ZERO, false)

func _update_aim_debug_visualizer(start: Vector3, end: Vector3, is_active: bool) -> void:
	var gm = get_tree().root.get_node_or_null("GameManager") if get_tree() and get_tree().root.has_node("GameManager") else null
	var is_debug_enabled = gm and ("debug_visualize_raycast" in gm) and gm.debug_visualize_raycast
	
	if not is_debug_enabled or not is_active:
		if is_instance_valid(_aim_debug_mesh):
			_aim_debug_mesh.visible = false
		if is_instance_valid(_aim_debug_marker):
			_aim_debug_marker.visible = false
		return
		
	if not is_instance_valid(_aim_debug_mesh):
		_aim_debug_mesh = MeshInstance3D.new()
		_aim_debug_mesh.name = "AimDebugRay"
		_aim_debug_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cyl = CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.008
		var mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.2, 0.8, 1.0, 0.85)
		cyl.material = mat
		_aim_debug_mesh.mesh = cyl
		if get_tree() and get_tree().current_scene:
			get_tree().current_scene.add_child(_aim_debug_mesh)
		
	if not is_instance_valid(_aim_debug_marker):
		_aim_debug_marker = MeshInstance3D.new()
		_aim_debug_marker.name = "AimDebugHitMarker"
		_aim_debug_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sph = SphereMesh.new()
		sph.radius = 0.04
		sph.height = 0.08
		var mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.2, 1.0, 0.5, 1.0)
		sph.material = mat
		_aim_debug_marker.mesh = sph
		if get_tree() and get_tree().current_scene:
			get_tree().current_scene.add_child(_aim_debug_marker)

	# Cast a true physics ray from gun muzzle towards intended target
	var aim_dir = -global_transform.basis.z
	if end != Vector3.ZERO and start.distance_squared_to(end) > 0.001:
		aim_dir = (end - start).normalized()
	elif camera and camera.camera:
		aim_dir = -camera.camera.global_transform.basis.z

	var ray_max_to = start + aim_dir * 1000.0
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(start, ray_max_to)
	query.collision_mask = 1 | 2 | 8192 # Layer 1 (World), Layer 2 (Weakpoints), Layer 14 (Hitboxes)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var exclude_nodes: Array = [get_rid()]
	for child in get_children():
		if child is CollisionObject3D:
			exclude_nodes.append(child.get_rid())
	query.exclude = exclude_nodes

	var result = space_state.intersect_ray(query)
	var final_hit_pos = ray_max_to
	var is_obstructed = false

	if result:
		final_hit_pos = result.position
		var debug_col = result.get("collider")
		if debug_col:
			var candidate: Node = debug_col
			while candidate and not candidate.has_method("request_full_hitboxes"):
				candidate = candidate.get_parent()
			if candidate and candidate.has_method("request_full_hitboxes"):
				candidate.request_full_hitboxes()
		# If the gun muzzle ray hits an obstacle earlier than the intended camera aim point (by > 30cm)
		if end != Vector3.ZERO and final_hit_pos.distance_to(start) < end.distance_to(start) - 0.3:
			is_obstructed = true
	else:
		final_hit_pos = start + aim_dir * 50.0

	var distance = start.distance_to(final_hit_pos)
	if distance > 0.01:
		_aim_debug_mesh.visible = true
		_aim_debug_marker.visible = true
		
		var cyl: CylinderMesh = _aim_debug_mesh.mesh as CylinderMesh
		if cyl:
			cyl.height = distance
			if cyl.material is StandardMaterial3D:
				# Orange warning if muzzle is obstructed by cover, cyan if clear line-of-sight
				(cyl.material as StandardMaterial3D).albedo_color = Color(1.0, 0.4, 0.1, 0.9) if is_obstructed else Color(0.2, 0.8, 1.0, 0.85)
			
		_aim_debug_mesh.global_position = (start + final_hit_pos) * 0.5
		var dir = start.direction_to(final_hit_pos)
		if abs(dir.dot(Vector3.UP)) > 0.99:
			_aim_debug_mesh.look_at(final_hit_pos, Vector3.RIGHT)
		else:
			_aim_debug_mesh.look_at(final_hit_pos, Vector3.UP)
		_aim_debug_mesh.rotate_object_local(Vector3.RIGHT, deg_to_rad(90))
		
		_aim_debug_marker.global_position = final_hit_pos
		var sph: SphereMesh = _aim_debug_marker.mesh as SphereMesh
		if sph and sph.material is StandardMaterial3D:
			(sph.material as StandardMaterial3D).albedo_color = Color(1.0, 0.2, 0.1, 1.0) if is_obstructed else Color(0.2, 1.0, 0.5, 1.0)
	else:
		_aim_debug_mesh.visible = false
		_aim_debug_marker.visible = false

func _find_nearby_npc_target(delta: float = 0.016) -> Vector3:
	if not enable_npc_head_glance:
		active_glance_npc = null
		return Vector3.ZERO

	# Block glance during post-action recovery blend-out (0.8s cooldown)
	if glance_recovery_cooldown > 0.0:
		active_glance_npc = null
		return Vector3.ZERO

	# Block glance during action camera sequences (Grab Win/Fail, Get Hit camera, etc.)
	if camera and camera.has_method("is_action_camera_active") and camera.is_action_camera_active():
		active_glance_npc = null
		return Vector3.ZERO

	# Disable glance during boolean flag actions
	if is_aimming or is_grab or is_quick_turn:
		active_glance_npc = null
		return Vector3.ZERO

	# Only allow glance when state machine is in clean locomotion/idle states (blocks Grab Fail/Win/Getup, Reload, Get_hit, Takedown, Die, etc.)
	var sm = _statemachine if is_instance_valid(_statemachine) else get_node_or_null("Statemachine")
	if sm and sm.current_state:
		var s_name = sm.current_state.name
		if s_name not in ["Idle", "Run", "Walk", "Sprint"]:
			active_glance_npc = null
			return Vector3.ZERO

	# Also block glance while AnimationTree root is still blending out of "Grab" path
	# (is_grab becomes false before the Win/Fail/Getup animation fully blends back to Main)
	if anim:
		var root_pb = anim.get("parameters/playback")
		if root_pb:
			var root_node = String(root_pb.get_current_node())
			if root_node == "Grab":
				active_glance_npc = null
				return Vector3.ZERO

	var player_head_pos = skeleton.global_position + Vector3(0, 1.6, 0) if skeleton else global_position + Vector3(0, 1.6, 0)
	var forward_dir = -global_transform.basis.z
	
	# Side detection cone based on inspector FOV angle
	var fov_threshold = cos(deg_to_rad(npc_glance_fov_deg))
	
	# Entry detection threshold
	var entry_dist_sq = max_npc_glance_distance * max_npc_glance_distance
	
	# Dynamic exit hysteresis threshold: scales with npc_glance_exit_multiplier!
	var dynamic_exit_distance = max_npc_glance_distance * npc_glance_exit_multiplier
	var exit_dist_sq = dynamic_exit_distance * dynamic_exit_distance
	
	# Validate currently active target first using the dynamic exit distance band
	var closest_target_node: Node3D = null
	var closest_npc_pos = Vector3.ZERO
	var min_dist_sq = entry_dist_sq
	
	if is_instance_valid(active_glance_npc) and active_glance_npc is Node3D:
		var current_npc_pos = active_glance_npc.global_position + Vector3(0, 1.5, 0)
		var exact_head = active_glance_npc.get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/Head")
		if exact_head and exact_head is Node3D:
			current_npc_pos = exact_head.global_position
			
		var dist_sq = player_head_pos.distance_squared_to(current_npc_pos)
		var dir_to_npc = (current_npc_pos - player_head_pos).normalized()
		if dist_sq < exit_dist_sq and forward_dir.dot(dir_to_npc) > fov_threshold:
			closest_target_node = active_glance_npc
			closest_npc_pos = current_npc_pos
			min_dist_sq = dist_sq

	# Throttle full NPC group scan to ~7 Hz (0.15s); keep active target position updated every frame
	_npc_glance_scan_timer -= delta
	if _npc_glance_scan_timer > 0.0:
		active_glance_npc = closest_target_node
		return closest_npc_pos
	_npc_glance_scan_timer = 0.15

	# Distance-cull candidates before resolving head nodes or skeleton bones
	var coarse_pad_dist := max_npc_glance_distance + 1.5
	var coarse_dist_sq := coarse_pad_dist * coarse_pad_dist
	for group_name in npc_groups:
		var nodes = get_tree().get_nodes_in_group(group_name)
		for node in nodes:
			if not is_instance_valid(node) or node == self or node == active_glance_npc:
				continue
			if node is Node3D:
				var approx_pos: Vector3 = (node as Node3D).global_position + Vector3(0, 1.5, 0)
				if player_head_pos.distance_squared_to(approx_pos) >= minf(min_dist_sq, coarse_dist_sq):
					continue
				var npc_pos = approx_pos
				var exact_head = node.get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/Head")
				if exact_head and exact_head is Node3D:
					npc_pos = exact_head.global_position
				elif "skeleton" in node and node.skeleton:
					var skel = node.skeleton
					var head_idx = skel.find_bone("DEF-spine.006")
					if head_idx != -1:
						npc_pos = skel.to_global(skel.get_bone_global_pose(head_idx).origin)
				
				var dist_sq = player_head_pos.distance_squared_to(npc_pos)
				if dist_sq < min_dist_sq:
					var dir_to_npc = (npc_pos - player_head_pos).normalized()
					if forward_dir.dot(dir_to_npc) > fov_threshold:
						min_dist_sq = dist_sq
						closest_npc_pos = npc_pos
						closest_target_node = node as Node3D
						
	active_glance_npc = closest_target_node
	return closest_npc_pos

func _update_skeleton_tilt(delta: float) -> void:
	if not rig:
		return

	# Calculate character's angular velocity around Y (yaw)
	var current_y_rot = atan2(global_transform.basis.z.x, global_transform.basis.z.z)
	var rotation_delta = angle_difference(last_y_rotation, current_y_rot)
	last_y_rotation = current_y_rot

	# Turn right (angular_velocity < 0) -> lean right (positive Z tilt)
	# Turn left (angular_velocity > 0) -> lean left (negative Z tilt)
	angular_velocity = 0.0
	if delta > 0.0:
		angular_velocity = clampf(rotation_delta / delta, -PI * 2.0, PI * 2.0)
	
	# Smooth the turn speed for step detection — reduces noise spikes
	# Fast smoothing toward higher values, fast decay toward zero.
	var raw_speed = abs(angular_velocity)
	if raw_speed > _smoothed_turn_speed:
		_smoothed_turn_speed = lerp(_smoothed_turn_speed, raw_speed, clampf(1.0 - exp(-25.0 * delta), 0.0, 1.0))
	else:
		_smoothed_turn_speed = lerp(_smoothed_turn_speed, raw_speed, clampf(1.0 - exp(-18.0 * delta), 0.0, 1.0))

	# Smooth directional angular velocity to eliminate visual jitter from mouse polling
	_smoothed_angular_velocity = lerp(_smoothed_angular_velocity, angular_velocity, clampf(1.0 - exp(-15.0 * delta), 0.0, 1.0))

	var current_tilt_sensitivity = rotation_tilt_sensitivity * 0.5 if is_aimming else rotation_tilt_sensitivity
	var turn_tilt_deg = -_smoothed_angular_velocity * current_tilt_sensitivity
	var turn_tilt_rad = deg_to_rad(turn_tilt_deg)
	
	# Reduce yaw sensitivity by half when aiming to keep shots steady
	var current_yaw_sensitivity = rotation_yaw_sensitivity * 0.5 if is_aimming else rotation_yaw_sensitivity
	var turn_yaw_deg = _smoothed_angular_velocity * current_yaw_sensitivity
	var turn_yaw_rad = deg_to_rad(turn_yaw_deg)

	# For Z turning lean, clamp it to the max tilt angle
	var target_z = clamp(turn_tilt_rad, deg_to_rad(-max_tilt_angle), deg_to_rad(max_tilt_angle))
	var target_y = clamp(turn_yaw_rad, deg_to_rad(-max_yaw_angle), deg_to_rad(max_yaw_angle))
	
	var sm = get_node_or_null("Statemachine")
	var is_reloading = sm and sm.current_state and sm.current_state.name == "Reload"
	if is_reloading:
		target_z = 0.0
		target_y = 0.0

	# Rotate the rig node on the Y-axis (yaw) for turning inertia
	# Z turning lean is now handled additively by the unified SpineLeanModifier
	var tilt_rig_weight = clampf(1.0 - exp(-TILT_SPEED * delta), 0.0, 1.0)
	rig.rotation.x = lerp_angle(rig.rotation.x, 0.0, tilt_rig_weight)
	rig.rotation.y = lerp_angle(rig.rotation.y, target_y, tilt_rig_weight)
	rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, tilt_rig_weight)

func update_crosshair_accuracy(delta: float) -> void:
	if not cross_hair:
		return

	var should_show_ch = is_aimming
	if get_tree().root.has_node("GameManager"):
		var gm = get_tree().root.get_node("GameManager")
		if not (gm.show_crosshair and gm.show_gameplay_ui):
			should_show_ch = false

	cross_hair.visible = should_show_ch
	if not is_aimming:
		focus_progress = 0.0
		return

	# Determine focus time based on air percentage
	var focus_time = 0.5
	if gun_controller and gun_controller.current_gun:
		var gun = gun_controller.current_gun
		var air_pct = gun.air / gun.max_air
		if air_pct < 0.5:
			if get_tree().root.has_node("GameManager") and GameManager.difficulty == GameManager.Difficulty.CASUAL:
				focus_time = 0.5 / 0.75 # penalty is -25% (speed is 0.75x normal)
			else:
				focus_time = 1.0 # penalty is -50% (speed is 0.50x normal)
			
	# Update focus progress
	var old_focus = focus_progress
	focus_progress += delta / focus_time
	focus_progress = clamp(focus_progress, 0.0, 1.0)
	
	# If just became fully focused, play a subtle pop animation
	if old_focus < 1.0 and focus_progress >= 1.0:
		var tween = create_tween()
		tween.tween_property(cross_hair, "scale", Vector2(1.15, 1.15), 0.07).set_ease(Tween.EASE_OUT)
		tween.tween_property(cross_hair, "scale", Vector2(1.0, 1.0), 0.07).set_ease(Tween.EASE_IN)
	
	# Update gun current_spread based on focus progress
	if gun_controller and gun_controller.current_gun:
		var gun = gun_controller.current_gun
		var is_shotgun = (gun is ShotgunWaterGun or gun.get_gun_name() == "Water shotgun")
		if is_shotgun:
			var min_sp = gun.max_spread * 0.75
			gun.current_spread = lerp(gun.max_spread, min_sp, focus_progress)
		else:
			if focus_progress >= 1.0:
				gun.current_spread = 0.0
			else:
				gun.current_spread = lerp(gun.max_spread, gun.min_spread, focus_progress)

func get_damage_multiplier() -> float:
	var mult = 1.0
	
	# 1. Focus bonus (50% increase)
	var eff_focus = focus_progress
	if gun_controller and gun_controller.current_gun and (gun_controller.current_gun.is_firing or gun_controller.current_gun.shoot_timer > 0.0):
		eff_focus = maxf(focus_progress, focus_at_shot)
	if eff_focus >= 1.0:
		mult *= 1.5
		
	# 2. Air-based modifier:
	# Full air amplifier (+15% damage bonus when air >= 100% or super pump active)
	# Low air reduction: discrete -10% for air < 50%, -15% for air <= 30%
	if gun_controller and gun_controller.current_gun:
		var gun = gun_controller.current_gun
		var air_pct = gun.get_effective_air_pct() if gun.has_method("get_effective_air_pct") else (gun.air / gun.max_air)
		if air_pct >= 1.0 or gun.is_super_active:
			mult *= 1.15
		elif air_pct < 0.5:
			var reduction = 0.15 if air_pct <= 0.3 else 0.10
			mult *= (1.0 - reduction)
			
	return mult

func notify_shot_fired() -> void:
	# Reset focus on shooting
	focus_at_shot = focus_progress
	focus_progress = 0.0
	snap_to_aim_instant()

func boost_aim_transition_fast() -> void:
	target_aim_speed_multiplier = 4.0
	aim_speed_multiplier = maxf(aim_speed_multiplier, 2.0)

func boost_aim_transition_2x() -> void:
	boost_aim_transition_fast()

func snap_to_aim_instant() -> void:
	current_aim_influence = 1.0
	if aim_bone:
		aim_bone.influence = 1.0
	if aim_bone2:
		aim_bone2.influence = 1.0
	if anim and anim_playback != "":
		sync_gun_animation_state()
		var pb = anim.get(anim_playback)
		if pb and pb.has_method("travel"):
			pb.travel("Aim")
		anim.advance(0.0)
		sync_gun_animation_state()
	if skeleton and skeleton.has_method("force_update_all_bone_transforms"):
		skeleton.force_update_all_bone_transforms()
	_update_aim_target(0.0)

func is_aim_transition_complete() -> bool:
	var sm = get_node_or_null("Statemachine")
	var is_aim_state = sm and sm.current_state and sm.current_state.name == "Aim"
	if not (is_aimming or is_aim_state):
		return false
	if current_aim_influence < 0.999:
		return false
	if anim and anim_playback != "":
		var pb = anim.get(anim_playback)
		if pb and pb.has_method("get_current_node"):
			if pb.get_current_node() != "Aim":
				return false
	target_aim_speed_multiplier = 1.0
	return true

func can_quick_turn() -> bool:
	return not is_quick_turn and quick_turn_cooldown <= 0.0

func is_quick_turn_input_just_pressed() -> bool:
	if Input.is_action_just_pressed("quick_turn"):
		return true
	
	var is_back_held: bool = Input.is_action_pressed("ui_down") or Input.is_action_pressed("move_back")
	var is_sprint_just: bool = Input.is_action_just_pressed("sprint")
	
	# Only trigger when holding Walk Back and pressing Shift
	if is_sprint_just and is_back_held:
		return true
		
	return false

func spawn_damage_popup(text_content: String, color: Color) -> void:
	if not cross_hair:
		return
		
	var label = Label.new()
	label.text = text_content
	label.set_script(preload("res://scripts/ui/popup_label.gd"))
	
	# Style the label
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_override("font", preload("res://scenes/font/iannnnnVCD 2007 Bold.ttf"))
	
	# Position: randomly left or right of the crosshair center
	var offset_x = randf_range(45.0, 75.0)
	if randf() > 0.5:
		offset_x = -offset_x
	var offset_y = randf_range(-15.0, 15.0)
	
	label.position = (cross_hair.size / 2.0) + Vector2(offset_x, offset_y) - Vector2(50, 10)
	
	# Give it a physics trajectory
	label.set("velocity", Vector2(offset_x * 1.5, randf_range(-150.0, -100.0)))
	label.set("gravity", 500.0)
	label.set("life_time", 1.2)
	
	cross_hair.add_child(label)
		
func set_velocity_from_motion(vel: Vector3)-> void:
	velocity.x = vel.x
	velocity.z = vel.z

func _physics_process(_delta: float) -> void:
	if is_in_shop:
		velocity.x = 0.0
		velocity.z = 0.0
		Motion.velocity = Vector3.ZERO
		if not is_on_floor():
			velocity.y += get_gravity().y * _delta
		else:
			velocity.y = 0.0
		move_and_slide()
		if _foot_ik and is_instance_valid(_foot_ik):
			_foot_ik.set_ik_enabled(enable_foot_ik and HP > 0)
		return

	if quick_turn_cooldown > 0.0:
		quick_turn_cooldown -= _delta
		
	var sm = _statemachine if is_instance_valid(_statemachine) else get_node_or_null("Statemachine")
	if sm and sm.current_state:
		var s_name = sm.current_state.name
		var is_locomotion = s_name in ["Idle", "Run", "Walk", "Sprint"]
		var is_cam_action = camera and camera.has_method("is_action_camera_active") and camera.is_action_camera_active()
		var is_in_action = is_aimming or is_grab or is_quick_turn or (!is_locomotion and is_cam_action) or (s_name != "" and not is_locomotion)

		if is_in_action:
			# Decelerate static Motion.velocity as well so exiting Aim/Reload/Action states does not cause a forward velocity jerk!
			Motion.velocity.x = move_toward(Motion.velocity.x, 0.0, 32.0 * _delta)
			Motion.velocity.z = move_toward(Motion.velocity.z, 0.0, 32.0 * _delta)
			
			if s_name == "Reload" or (s_name == "Grab" and not sm.current_state.get("is_exiting")) or (is_aimming and Motion.input_dir == Vector2.ZERO) or s_name in ["Knockdown", "Die", "Takedown"]:
				var block_move = true
				if s_name == "Reload":
					var rel_state = sm.current_state
					var is_pistol_qte = is_instance_valid(rel_state.get("qte_hud")) and rel_state.qte_hud.mode == "qte"
					if is_pistol_qte and not rel_state.get("block_movement_during_qte"):
						block_move = false
				
				if block_move:
					velocity.x = Motion.velocity.x
					velocity.z = Motion.velocity.z
		
	var in_get_hit: bool = sm != null and sm.current_state != null and sm.current_state.name == "Get_hit"
	if not in_get_hit:
		if not is_on_floor():
			velocity.y += get_gravity().y * _delta
		else:
			velocity.y = 0.0

	move_and_slide()

	if _foot_ik and is_instance_valid(_foot_ik):
		var ik_allowed := enable_foot_ik and not is_grab and not is_knockdown and HP > 0
		if ik_allowed and sm and sm.current_state:
			if sm.current_state.name in ["Grab", "Takedown", "Knockdown", "Die"]:
				ik_allowed = false
		_foot_ik.set_ik_enabled(ik_allowed)
	
	# Process footstep sound logic based on animation play position and loaded markers
	if HP > 0:
		var statemachine = _statemachine if is_instance_valid(_statemachine) else get_node_or_null("Statemachine")
		if statemachine and statemachine.current_state and statemachine.current_state.name in ["Idle", "Aim", "Run", "Sprint"]:
			var pb = anim.get(anim_playback)
			if pb:
				var current_node = pb.get_current_node()
				var is_moving = Vector2(velocity.x, velocity.z).length_squared() > 0.05 or Motion.input_dir != Vector2.ZERO
				var is_sprinting = (statemachine.current_state.name == "Sprint") or (Input.is_action_pressed("sprint") and not is_aimming)
				var min_cooldown = 110 if is_sprinting else 200

				if is_moving and (current_node == "Run" or current_node == "Aim" or current_node == "Sprint"):
					# Walking or sprinting
					_turn_last_norm_pos = -1.0 # reset turn pos
					_pending_stop_footstep = true
					var length = 0.8 if is_sprinting else 1.0
					var play_pos = pb.get_current_play_position()
					var norm_pos = fmod(play_pos / length, 1.0)
					
					# Check crossings for each marker
					if _last_norm_pos >= 0.0:
						for marker_ratio in _walk_markers:
							if _last_norm_pos > norm_pos: # Wrap around!
								if _last_norm_pos < marker_ratio or norm_pos >= marker_ratio:
									var now = Time.get_ticks_msec()
									if now - _last_step_time > min_cooldown:
										_last_step_time = now
										SoundManager.play_3d("leon_footstep", self)
									break
							else:
								if _last_norm_pos < marker_ratio and norm_pos >= marker_ratio:
									var now = Time.get_ticks_msec()
									if now - _last_step_time > min_cooldown:
										_last_step_time = now
										SoundManager.play_3d("leon_footstep", self)
									break
					_last_norm_pos = norm_pos
				elif _is_turning and abs(_current_turn_anim_scale) > 0.01:
					# Rotating in place
					_last_norm_pos = -1.0 # reset walk pos
					_pending_stop_footstep = false
				else:
					# Stopped moving and stopped rotating
					if _pending_stop_footstep and current_node == "Idle":
						var now = Time.get_ticks_msec()
						if now - _last_step_time > min_cooldown:
							_last_step_time = now
							SoundManager.play_3d("leon_footstep", self)
						_pending_stop_footstep = false
					_last_norm_pos = -1.0
					_turn_last_norm_pos = fmod(_anim_time / 1.06, 1.0)

			else:
				_last_norm_pos = -1.0
				_turn_last_norm_pos = fmod(_anim_time / 1.06, 1.0)
		else:
			_last_norm_pos = -1.0
			_turn_last_norm_pos = fmod(_anim_time / 1.06, 1.0)
	else:
		_last_norm_pos = -1.0
		_turn_last_norm_pos = -1.0


	

	if nav_agent and nav_agent.avoidance_enabled:
		nav_agent.set_velocity(velocity)
	if player_obstacle:
		player_obstacle.velocity = velocity
		# Disable avoidance when aiming to prevent enemies/follower from sliding/dodging sideways 
		# due to skeleton/Hitbox_F2 rotation sweeps.
		player_obstacle.avoidance_enabled = not is_aimming

#func change_gun():
#	if gun_controller:
#		gun_controller.next_gun()
#		curr_gun_index = gun_controller.current_gun_index
#	else:
#		if curr_gun_index == gun_list.size()-1:
#			curr_gun_index = 0
#		else:
#			curr_gun_index +=1
#		curr_gun = gun_list[curr_gun_index]

func is_invulnerable() -> bool:
	if is_stunned:
		return true

	# 1. Check StateMachine state
	var sm = get_node_or_null("Statemachine")
	if sm and sm.current_state:
		var state_name = sm.current_state.name
		if state_name in ["Grab", "Get_hit", "Knockdown", "Takedown", "Die"]:
			return true
			
	# 2. Check AnimationTree active state (to prevent desyncs during animation transitions)
	if anim:
		var pb = anim.get("parameters/playback")
		if pb:
			var current_node = String(pb.get_current_node())
			if current_node in ["Hit", "Grab", "Knockdown", "Takedown", "Die"]:
				return true
				
	return false

func take_damage(amount: int, ignore_stun_and_invulnerable: bool = false, attacker: Node3D = null) -> void:
	if not ignore_stun_and_invulnerable and (is_stunned or is_invulnerable()):
		return

	# Determine hit direction (front vs back) using spatial vector geometry
	var location = null
	var hit_source_pos: Vector3 = Vector3.ZERO
	var has_hit_source: bool = false
	
	if is_instance_valid(attacker):
		hit_source_pos = attacker.global_position
		has_hit_source = true
	else:
		# Try to resolve attacker from overlapping attack areas
		var detected_enemy: Node = null
		if hitboxF:
			for area in hitboxF.get_overlapping_areas():
				if area.is_in_group("enemy_attack"):
					detected_enemy = _find_enemy_from_area(area)
					if detected_enemy:
						break
		if not detected_enemy and hitboxB:
			for area in hitboxB.get_overlapping_areas():
				if area.is_in_group("enemy_attack"):
					detected_enemy = _find_enemy_from_area(area)
					if detected_enemy:
						break
						
		if is_instance_valid(detected_enemy) and detected_enemy is Node3D:
			hit_source_pos = detected_enemy.global_position
			has_hit_source = true
		elif Hit_info.bullet and is_instance_valid(Hit_info.bullet):
			hit_source_pos = Hit_info.bullet.global_position
			has_hit_source = true
		else:
			# Fallback: check closest enemy within melee attack range
			var nearest_dist = 3.5
			var enemies = get_tree().get_nodes_in_group("enemies")
			for enemy_node in enemies:
				if is_instance_valid(enemy_node) and enemy_node is Node3D and not enemy_node.get("is_defeated"):
					var d = global_position.distance_to(enemy_node.global_position)
					if d < nearest_dist:
						nearest_dist = d
						hit_source_pos = enemy_node.global_position
						has_hit_source = true

	if has_hit_source:
		var to_source = hit_source_pos - global_position
		to_source.y = 0.0
		if to_source.length_squared() > 0.001:
			var local_dir = global_transform.basis.inverse() * to_source.normalized()
			# In Godot local space: -Z is forward/front and +Z is backward/back
			location = "front" if local_dir.z < 0.0 else "back"

	if location == null:
		# Fallback to existing Hit_info or default to front
		if Hit_info.location != null:
			location = Hit_info.location
		else:
			location = "front"
			
	Hit_info.location = location

	lost_HP(amount)
	print("[Player] Took %d damage — HP: %d/%d (Hit: %s)" % [amount, HP, MaxHP, location])
	if face_controller:
		face_controller.notify_hit()

	var is_fatal: bool = (HP <= 0)

	# Transition to Get_hit state for melee hit (both non-fatal and fatal hits play hit reaction first)
	var sm = get_node_or_null("Statemachine")
	if sm and sm.current_state and sm.current_state.name != "Get_hit" and sm.current_state.name != "Grab" and sm.current_state.name != "Die" and sm.current_state.name != "Knockdown" and sm.current_state.name != "Takedown":
		hit_damage_already_applied = true
		pending_die_after_hit = is_fatal
		sm._change_state("Get_hit")
	elif is_fatal:
		force_die()

func lost_HP(amount):
	if get_tree().root.has_node("GameManager"):
		get_tree().root.get_node("GameManager").register_player_damage(amount)
	if HP -amount <= 0:
		HP = 0
	else:
		HP -=amount
	
	if camera and camera.has_method("trigger_get_hit_shake"):
		var loc = Hit_info.location if ("location" in Hit_info and Hit_info.location) else "front"
		camera.trigger_get_hit_shake(loc)

func force_die() -> void:
	var already_dead = (HP <= 0)
	HP = 0
	if not already_dead:
		print("[Player] Force Dead")
		var sm = get_node_or_null("Statemachine")
		if sm and sm.current_state and sm.current_state.name != "Die":
			sm._change_state("Die")
		
		# Notify follower to duck infinitely
		var follower = get_tree().get_first_node_in_group("Anchalee")
		if follower and follower.has_method("on_player_died"):
			follower.on_player_died()

func is_dead() -> bool:
	return HP <= 0

func _on_restart_pressed() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().call_deferred("change_scene_to_file", "res://scenes/startup.tscn")

func _on_exit_pressed() -> void:
	get_tree().quit()
		
func Heal(amount):
	if HP +amount >= MaxHP:
		HP = MaxHP
	else:
		HP +=amount
		
func check_if_near_stun(delta: float = -1.0):
	if delta > 0.0 and is_in_shop == _last_stun_in_shop and nearby_merchant == _last_stun_merchant:
		_stun_check_timer -= delta
		if _stun_check_timer > 0.0:
			return
		_stun_check_timer = 0.10
	else:
		_stun_check_timer = 0.10
	_last_stun_in_shop = is_in_shop
	_last_stun_merchant = nearby_merchant

	is_near_stunt = false
	near_enemy_list.clear()
	
	if stun_detect:
		var areas := stun_detect.get_overlapping_areas()
		for a in areas:
			if not a:
				continue
			var body = _find_enemy_from_area(a)
			if body is EnemyBase and not body.is_defeated:
				if not near_enemy_list.has(body):
					near_enemy_list.append(body)
					
		var valid_list = []
		for i in near_enemy_list:
			if is_instance_valid(i) and not i.is_queued_for_deletion():
				valid_list.append(i)
				if i.has_method("is_takedownable") and i.is_takedownable():
					is_near_stunt = true
		near_enemy_list = valid_list
	
	var is_near_merchant: bool = is_instance_valid(nearby_merchant) and not is_in_shop
	
	var sm_player = _statemachine if is_instance_valid(_statemachine) else get_node_or_null("Statemachine")
	if sm_player and sm_player.current_state and sm_player.current_state.name in ["Takedown", "Grab", "Get_hit", "Die"]:
		is_near_stunt = false
		is_near_merchant = false
	if HP <= 0:
		is_near_stunt = false
		is_near_merchant = false
	
	var should_show_prompt = is_near_stunt or is_near_merchant
	if get_tree().root.has_node("GameManager"):
		var gm = get_tree().root.get_node("GameManager")
		if not (gm.show_takedown_prompt and gm.show_gameplay_ui):
			should_show_prompt = false
	
	if not takedown_prompt_label:
		var hud = get_tree().get_first_node_in_group("player_ui") as PlayerStatHUD
		if hud and hud.takedown_prompt_label:
			takedown_prompt_label = hud.takedown_prompt_label
		else:
			takedown_prompt_label = find_child("TakedownPrompt", true, false) as Label

	if takedown_prompt_label:
		if should_show_prompt:
			var lang = "en"
			if get_tree().root.has_node("GameManager"):
				lang = GameManager.selected_language
			
			var desired_text := ""
			if is_near_stunt and is_near_merchant:
				desired_text = "กด E ปะแป้ง\nกด F คุย" if lang == "th" else "[E] Takedown\n[F] Talk"
			elif is_near_merchant:
				desired_text = "กด F คุย" if lang == "th" else "[F] Talk"
			else:
				desired_text = "กด E ปะแป้ง" if lang == "th" else "[E] Takedown"
			if desired_text != _last_prompt_text:
				takedown_prompt_label.text = desired_text
				_last_prompt_text = desired_text
			if not _last_prompt_visible or not takedown_prompt_label.visible:
				takedown_prompt_label.visible = true
				_last_prompt_visible = true
		else:
			if _last_prompt_visible or takedown_prompt_label.visible:
				takedown_prompt_label.visible = false
				_last_prompt_visible = false

func aim_bone_on(value):
	aim_bone.active = value
	aim_bone2.active = value

func cancel_aim() -> void:
	is_aimming = false
	aim_blocked_until_release = true
	aim_bone_on(false)
	if camera and camera.has_method("exit_aim"):
		camera.exit_aim()

func can_aim() -> bool:
	if is_in_shop:
		return false
	if HP <= 0:
		return false
	if is_grab:
		return false
	var hud = get_tree().get_first_node_in_group("reload_qte_hud") as ReloadQteHud if get_tree() else null
	if hud != null and hud.visible and hud.mode == "superpump":
		return false
		
	var sm = get_node_or_null("Statemachine")
	if sm and sm.current_state:
		var state_name = sm.current_state.name
		if state_name in ["Grab", "Get_hit", "Knockdown", "Takedown", "Die", "Reload"]:
			return false
			
	if anim:
		var pb = anim.get("parameters/playback")
		if pb:
			var current_node = String(pb.get_current_node())
			if current_node in ["Hit", "Grab", "Knockdown", "Takedown", "Die"]:
				return false
				
	return true

func pickup_detect_area(area: Area3D):
	if area.is_in_group("object"):
		area._collect()

func set_hitboxes_enabled(enabled: bool) -> void:
	if hitboxF:
		hitboxF.monitoring = enabled
		hitboxF.monitorable = enabled
	if hitboxB:
		hitboxB.monitoring = enabled
		hitboxB.monitorable = enabled
	var nodes = get_tree().get_nodes_in_group("player_hitbox") if get_tree() else []
	for area in nodes:
		if area is Area3D:
			area.monitoring = enabled
			area.monitorable = enabled

func _connect_player_hitboxes() -> void:
	var nodes = get_tree().get_nodes_in_group("player_hitbox")
	for area in nodes:
		for child in area.get_children():
			if child is PlayerHitboxZone:
				# Connect with argument (the area that triggered the grab)
				if not child.Grabbed.is_connected(on_hitbox_grabbed_with_area):
					child.Grabbed.connect(on_hitbox_grabbed_with_area)
	if hitboxF and not hitboxF.body_entered.is_connected(_on_hitbox_body_entered_front):
		hitboxF.body_entered.connect(_on_hitbox_body_entered_front)
	if hitboxB and not hitboxB.body_entered.is_connected(_on_hitbox_body_entered_back):
		hitboxB.body_entered.connect(_on_hitbox_body_entered_back)

func _on_hitbox_body_entered_front(body: Node3D) -> void:
	_on_hitbox_body_entered(body, "front")

func _on_hitbox_body_entered_back(body: Node3D) -> void:
	_on_hitbox_body_entered(body, "back")

func _on_hitbox_body_entered(body: Node3D, location: String) -> void:
	if is_stunned or is_invulnerable():
		return
	
	# Only count actual bullets/projectiles
	if not (body.is_in_group("bullet") or body.is_in_group("enemy_projectile") or body.is_in_group("projectile")):
		return
	
	# Compute spatial position of projectile relative to player to avoid clipping box error
	var final_location = location
	var to_bullet = body.global_position - global_position
	to_bullet.y = 0.0
	if to_bullet.length_squared() > 0.001:
		var local_dir = global_transform.basis.inverse() * to_bullet.normalized()
		final_location = "front" if local_dir.z < 0.0 else "back"

	# Bullet hit
	Hit_info.bullet = body
	Hit_info.location = final_location
	hit_damage_already_applied = false
	
	var sm = get_node_or_null("Statemachine")
	if sm and sm.current_state and sm.current_state.name != "Get_hit" and sm.current_state.name != "Grab" and sm.current_state.name != "Die" and sm.current_state.name != "Knockdown" and sm.current_state.name != "Takedown":
		sm._change_state("Get_hit")

func on_hitbox_grabbed_with_area(area: Area3D) -> void:
	if is_invulnerable():
		print("[Player] Ignore grab because player is invulnerable")
		return

	# Store the last grab source so player_grab can reference enemy UI
	self._last_grab_area = area
	# Try to find an enemy node associated with the area
	var possible_enemy = null
	var node: Node = area
	while node != null:
		if node.is_in_group("enemies"):
			possible_enemy = node
			break
		node = node.get_parent()
	# set a property for debugging/usage by states
	self._last_grabber = possible_enemy
	# Switch to Grab state on player's state machine
	var sm = get_node_or_null("Statemachine")
	if sm:
		sm._change_state("Grab")

	if camera and camera.has_method("trigger_grab_shake"):
		camera.trigger_grab_shake()

func attempt_takedown() -> bool:
	# Called when player presses takedown and is_near_stunt is true.
	if not stun_detect:
		return false
	takedown_target = null
	
	var best_enemy: Node = null
	var best_score: float = -99999.0
	
	# Detect center & forward vector of Stunned detect2 / player
	var detector_pos: Vector3 = stun_detect.global_position
	var forward_dir: Vector3 = -global_transform.basis.z.normalized()
	
	var candidates: Array[Node] = []
	var areas := stun_detect.get_overlapping_areas()
	for a in areas:
		if not a:
			continue
		var enemy := _find_enemy_from_area(a)
		if enemy and not (enemy in candidates):
			candidates.append(enemy)
			
	for e in near_enemy_list:
		if e and not (e in candidates):
			candidates.append(e)
			
	for enemy in candidates:
		if enemy.has_method("is_takedownable") and enemy.is_takedownable():
			var to_enemy = (enemy.global_position - detector_pos)
			to_enemy.y = 0.0
			var dist = to_enemy.length()
			var dir = to_enemy.normalized() if dist > 0.001 else forward_dir
			
			# Score combines forward alignment (dot product) and distance
			var dot = forward_dir.dot(dir) # 1.0 = directly in front
			var score = (dot * 10.0) - dist
			
			if score > best_score:
				best_score = score
				best_enemy = enemy
				
	if best_enemy:
		takedown_target = best_enemy
		if "is_targeted_for_takedown" in best_enemy:
			best_enemy.is_targeted_for_takedown = true
		var hud = get_tree().get_first_node_in_group("player_ui") as PlayerStatHUD if get_tree() else null
		if hud and hud.interaction_point_hud and hud.interaction_point_hud.has_method("trigger_enemy_pop_out"):
			hud.interaction_point_hud.trigger_enemy_pop_out(best_enemy)
		return true
		
	return false

func _find_enemy_from_area(area: Area3D) -> Node:
	var node = area
	while node:
		if node is EnemyBase:
			return node
		node = node.get_parent()
	return null


func _on_stunned_detect_2_area_entered(_area: Area3D) -> void:
	pass


func _on_stunned_detect_2_area_exited(_area: Area3D) -> void:
	pass


func _setup_idle_turn_blending() -> void:
	if not anim:
		return
	
	var root = anim.tree_root as AnimationNodeStateMachine
	if not root:
		return
	var main_state = root.get_node("Main") as AnimationNodeStateMachine
	if not main_state:
		return
		
	var idle_sm = main_state.get_node("Idle") as AnimationNodeStateMachine
	if idle_sm:
		_apply_blend_trees_to_sm(idle_sm)
		
	var qt_sm = main_state.get_node("QT") as AnimationNodeStateMachine
	if qt_sm:
		_apply_blend_trees_to_sm(qt_sm, true)

	_configure_aim_shot_oneshot(main_state)

	sync_gun_animation_state()
	anim.advance(0.0)


func _configure_aim_shot_oneshot(main_state: AnimationNodeStateMachine) -> void:
	if not anim or not main_state:
		return

	# 1. Copy ORG-shoulder.L/R position_3d tracks from gun_aim/pis_aim into gun_aim/shot
	# so AnimationNodeOneShot (MIX_MODE_BLEND) does not snap shoulders to rest pose and teleport back on end.
	var anim_player := anim.get_node_or_null(anim.anim_player) as AnimationPlayer
	if anim_player and anim_player.has_animation("gun_aim/pis_aim") and anim_player.has_animation("gun_aim/shot"):
		var pis_aim_anim: Animation = anim_player.get_animation("gun_aim/pis_aim")
		var shot_anim: Animation = anim_player.get_animation("gun_aim/shot")
		if pis_aim_anim and shot_anim:
			for shoulder_path in [NodePath("rig/Skeleton3D:ORG-shoulder.L"), NodePath("rig/Skeleton3D:ORG-shoulder.R")]:
				if shot_anim.find_track(shoulder_path, Animation.TYPE_POSITION_3D) == -1:
					var src_idx: int = pis_aim_anim.find_track(shoulder_path, Animation.TYPE_POSITION_3D)
					if src_idx != -1 and pis_aim_anim.track_get_key_count(src_idx) > 0:
						var pos_val: Vector3 = pis_aim_anim.position_track_interpolate(src_idx, 0.0)
						var dst_idx: int = shot_anim.add_track(Animation.TYPE_POSITION_3D)
						shot_anim.track_set_path(dst_idx, shoulder_path)
						shot_anim.track_set_interpolation_type(dst_idx, Animation.INTERPOLATION_LINEAR)
						shot_anim.position_track_insert_key(dst_idx, 0.0, pos_val)

	# 2. Configure native AnimationNodeOneShot smooth fade-in / ease-out fade-out
	var aim_sm := main_state.get_node("Aim") as AnimationNodeStateMachine
	if not aim_sm or not aim_sm.has_node("BlendTree"):
		return
	var blend_tree := aim_sm.get_node("BlendTree") as AnimationNodeBlendTree
	if not blend_tree or not blend_tree.has_node("OneShot"):
		return
	var oneshot := blend_tree.get_node("OneShot") as AnimationNodeOneShot
	if not oneshot:
		return

	oneshot.fadein_time = 0.03
	oneshot.fadeout_time = 0.10
	var fadeout_curve := Curve.new()
	fadeout_curve.add_point(Vector2(0.0, 0.0), 0.0, 0.0)
	fadeout_curve.add_point(Vector2(1.0, 1.0), 2.0, 0.0)
	oneshot.fadeout_curve = fadeout_curve


func _apply_blend_trees_to_sm(sm: AnimationNodeStateMachine, is_qt: bool = false) -> void:
	var leg_bones = [
		"DEF-thigh.L", "DEF-thigh.R",
		"DEF-shin.L", "DEF-shin.R",
		"DEF-foot.L", "DEF-foot.R",
		"DEF-toe.L", "DEF-toe.R",
		"ORG-thigh.L", "ORG-thigh.R",
		"ORG-shin.L", "ORG-shin.R",
		"ORG-foot.L", "ORG-foot.R",
		"ORG-toe.L", "ORG-toe.R"
	]

	var upper_body_bones = [
		"DEF-spine", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-spine.004", "DEF-spine.005", "DEF-spine.006",
		"MCH-hand_ik.parent.R", "MCH-spine", "MCH-torso.parent", "MCH-upper_arm_ik_target.parent.L", "MCH-upper_arm_ik_target.parent.R",
		"chest", "hand_ik.R", "spine_fk", "torso", "upper_arm_ik_target.L", "upper_arm_ik_target.R"
	]

	# 1. Setup Pistol (Pis)
	var pis_blend_tree = AnimationNodeBlendTree.new()
	
	var pis_idle_anim = AnimationNodeAnimation.new()
	pis_idle_anim.animation = "Gun_idle/pis_idle"
	pis_blend_tree.add_node("IdleAnim", pis_idle_anim)
	
	var walk_side_anim = AnimationNodeAnimation.new()
	walk_side_anim.animation = "walk/walk_side"
	pis_blend_tree.add_node("WalkSideAnim", walk_side_anim)
	
	var seek_node = AnimationNodeTimeSeek.new()
	pis_blend_tree.add_node("TimeSeek", seek_node)
	
	var time_scale_node = AnimationNodeTimeScale.new()
	pis_blend_tree.add_node("TimeScale", time_scale_node)
	
	var blend_node = AnimationNodeBlend2.new()
	blend_node.filter_enabled = true
	for bone in leg_bones:
		blend_node.set_filter_path(NodePath("rig/Skeleton3D:" + bone), true)
	pis_blend_tree.add_node("Blend2", blend_node)
	
	if is_qt:
		var qt_anim = AnimationNodeAnimation.new()
		qt_anim.animation = "QT/Base"
		pis_blend_tree.add_node("QTAnim", qt_anim)
		
		var upper_blend_node = AnimationNodeBlend2.new()
		upper_blend_node.filter_enabled = true
		for bone in upper_body_bones:
			upper_blend_node.set_filter_path(NodePath("rig/Skeleton3D:" + bone), true)
		pis_blend_tree.add_node("UpperBlend", upper_blend_node)
		
		pis_blend_tree.connect_node("TimeSeek", 0, "WalkSideAnim")
		pis_blend_tree.connect_node("TimeScale", 0, "TimeSeek")
		pis_blend_tree.connect_node("Blend2", 0, "IdleAnim")
		pis_blend_tree.connect_node("Blend2", 1, "TimeScale")
		pis_blend_tree.connect_node("UpperBlend", 0, "Blend2")
		pis_blend_tree.connect_node("UpperBlend", 1, "QTAnim")
		pis_blend_tree.connect_node("output", 0, "UpperBlend")
	else:
		pis_blend_tree.connect_node("TimeSeek", 0, "WalkSideAnim")
		pis_blend_tree.connect_node("TimeScale", 0, "TimeSeek")
		pis_blend_tree.connect_node("Blend2", 0, "IdleAnim")
		pis_blend_tree.connect_node("Blend2", 1, "TimeScale")
		pis_blend_tree.connect_node("output", 0, "Blend2")
	
	sm.remove_node("Pis")
	sm.add_node("Pis", pis_blend_tree)

	# 2. Setup Shotgun/Rifle (Shot)
	var shot_blend_tree = AnimationNodeBlendTree.new()
	
	var shot_idle_anim = AnimationNodeAnimation.new()
	shot_idle_anim.animation = "Gun_idle/shotgun_idle"
	shot_blend_tree.add_node("IdleAnim", shot_idle_anim)
	
	var shot_walk_side_anim = AnimationNodeAnimation.new()
	shot_walk_side_anim.animation = "walk/walk_side"
	shot_blend_tree.add_node("WalkSideAnim", shot_walk_side_anim)
	
	var shot_seek_node = AnimationNodeTimeSeek.new()
	shot_blend_tree.add_node("TimeSeek", shot_seek_node)
	
	var shot_time_scale_node = AnimationNodeTimeScale.new()
	shot_blend_tree.add_node("TimeScale", shot_time_scale_node)
	
	var shot_blend_node = AnimationNodeBlend2.new()
	shot_blend_node.filter_enabled = true
	for bone in leg_bones:
		shot_blend_node.set_filter_path(NodePath("rig/Skeleton3D:" + bone), true)
	shot_blend_tree.add_node("Blend2", shot_blend_node)
	
	if is_qt:
		var shot_qt_anim = AnimationNodeAnimation.new()
		shot_qt_anim.animation = "QT/Base"
		shot_blend_tree.add_node("QTAnim", shot_qt_anim)
		
		var shot_upper_blend_node = AnimationNodeBlend2.new()
		shot_upper_blend_node.filter_enabled = true
		var shot_upper_body_bones = [
			"DEF-spine", "DEF-spine.001", "DEF-spine.002", "DEF-spine.003", "DEF-spine.004", "DEF-spine.005", "DEF-spine.006",
			"MCH-spine", "MCH-torso.parent",
			"chest", "spine_fk", "torso"
		]
		for bone in shot_upper_body_bones:
			shot_upper_blend_node.set_filter_path(NodePath("rig/Skeleton3D:" + bone), true)
		shot_blend_tree.add_node("UpperBlend", shot_upper_blend_node)
		
		shot_blend_tree.connect_node("TimeSeek", 0, "WalkSideAnim")
		shot_blend_tree.connect_node("TimeScale", 0, "TimeSeek")
		shot_blend_tree.connect_node("Blend2", 0, "IdleAnim")
		shot_blend_tree.connect_node("Blend2", 1, "TimeScale")
		shot_blend_tree.connect_node("UpperBlend", 0, "Blend2")
		shot_blend_tree.connect_node("UpperBlend", 1, "QTAnim")
		shot_blend_tree.connect_node("output", 0, "UpperBlend")
	else:
		shot_blend_tree.connect_node("TimeSeek", 0, "WalkSideAnim")
		shot_blend_tree.connect_node("TimeScale", 0, "TimeSeek")
		shot_blend_tree.connect_node("Blend2", 0, "IdleAnim")
		shot_blend_tree.connect_node("Blend2", 1, "TimeScale")
		shot_blend_tree.connect_node("output", 0, "Blend2")
	
	var shot_node_name = "Shot" if is_qt else "Shotgun"
	sm.remove_node(shot_node_name)
	sm.add_node(shot_node_name, shot_blend_tree)

	# 3. Recreate transitions
	var t_start_pis = AnimationNodeStateMachineTransition.new()
	t_start_pis.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t_start_pis.advance_condition = "pis"
	sm.add_transition("Start", "Pis", t_start_pis)
	
	var t_start_shot = AnimationNodeStateMachineTransition.new()
	t_start_shot.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t_start_shot.advance_condition = "shot"
	sm.add_transition("Start", shot_node_name, t_start_shot)
	
	var t_pis_shot = AnimationNodeStateMachineTransition.new()
	t_pis_shot.xfade_time = 0.2
	sm.add_transition("Pis", shot_node_name, t_pis_shot)
	
	var t_shot_pis = AnimationNodeStateMachineTransition.new()
	t_shot_pis.xfade_time = 0.2
	sm.add_transition(shot_node_name, "Pis", t_shot_pis)

	var t_pis_end = AnimationNodeStateMachineTransition.new()
	t_pis_end.xfade_time = 0.2
	sm.add_transition("Pis", "End", t_pis_end)
	
	var t_shot_end = AnimationNodeStateMachineTransition.new()
	t_shot_end.xfade_time = 0.2
	sm.add_transition(shot_node_name, "End", t_shot_end)

	if not is_qt and sm.has_node("Rifle"):
		var t_start_rifle = AnimationNodeStateMachineTransition.new()
		t_start_rifle.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		t_start_rifle.advance_condition = "rifle"
		sm.add_transition("Start", "Rifle", t_start_rifle)

		var t_pis_rifle = AnimationNodeStateMachineTransition.new()
		t_pis_rifle.xfade_time = 0.2
		sm.add_transition("Pis", "Rifle", t_pis_rifle)

		var t_rifle_pis = AnimationNodeStateMachineTransition.new()
		t_rifle_pis.xfade_time = 0.2
		sm.add_transition("Rifle", "Pis", t_rifle_pis)

		var t_rifle_shot = AnimationNodeStateMachineTransition.new()
		t_rifle_shot.xfade_time = 0.2
		sm.add_transition("Rifle", shot_node_name, t_rifle_shot)
		
		var t_shot_rifle = AnimationNodeStateMachineTransition.new()
		t_shot_rifle.xfade_time = 0.2
		sm.add_transition(shot_node_name, "Rifle", t_shot_rifle)
func _update_idle_turn_blend(delta: float) -> void:
	if not anim:
		return
		
	# Check if the player is in the Idle or Quick_turn state of the StateMachine
	var is_active_state = false
	var sm = get_node_or_null("Statemachine")
	var current_state_name = ""
	if sm and sm.current_state:
		current_state_name = sm.current_state.name
		if current_state_name == "Idle" or current_state_name == "Quick_turn":
			is_active_state = true
		
	var target_blend = 0.0
	var target_scale = _last_active_scale
	
	if is_active_state:
		var turn_speed = _smoothed_turn_speed
		# Hysteresis threshold to prevent jitter when turning mouse slowly
		var is_turning_now = false
		# During Quick Turn, the 180° rotation tween generates massive angular_velocity
		# from rotation.y delta. Suppress sidestep detection so QT Blend2 stays at 0.0.
		if current_state_name == "Quick_turn":
			is_turning_now = true
		elif _is_turning:
			is_turning_now = (turn_speed > 0.015)
		else:
			is_turning_now = (turn_speed > 0.08)
		
		if is_turning_now:
			_is_returning_to_neutral = false
			_stop_timer = 0.0
			
			# Update turning direction with latching logic:
			# Keep turning one way until we stop or move mouse in opposite direction with threshold
			if _turn_direction == 0.0:
				if angular_velocity > 0.01:
					_turn_direction = 1.0 # Left
				elif angular_velocity < -0.01:
					_turn_direction = -1.0 # Right
				else:
					_turn_direction = -1.0 # Default right for QuickTurn
			else:
				# Opposing threshold to change direction
				if _turn_direction == 1.0 and angular_velocity < -0.1:
					_turn_direction = -1.0
				elif _turn_direction == -1.0 and angular_velocity > 0.1:
					_turn_direction = 1.0
			
			# Speed mult: 0.6 at minimum (slow turn) up to 1.2 at max turn speed.
			var speed_mult = clamp(0.6 + _smoothed_turn_speed * turn_speed_scale_factor, 0.6, 1.2)
			var scale_magnitude = turn_anim_speed * speed_mult
			if current_state_name == "Quick_turn":
				# Calculate target_scale so 1 full step (0.53s animation time) finishes exactly as the 180° rotation completes
				var sync_scale = 0.53 / max(quick_turn_speed, 0.1)
				speed_mult = sync_scale / max(turn_anim_speed, 0.1)
				scale_magnitude = sync_scale
			_last_speed_mult = speed_mult
			_linger_speed_mult = speed_mult  # track live; will decay slowly once stop step begins
			
			# If turning left, scale is negative (play backward), else positive
			target_scale = -scale_magnitude if _turn_direction == 1.0 else scale_magnitude
			_last_active_scale = target_scale
			
			if not _is_turning:
				_is_turning = true
				_peak_blend = 1.0
				_trigger_turn_seek()
				
			target_blend = 1.0
			
			var c_blend = anim.get("parameters/Main/Idle/Pis/Blend2/blend_amount")
			if c_blend != null:
				_peak_blend = max(_peak_blend, c_blend)
		else:
			# Stopped rotating. Start returning to neutral instantly.
			if _is_turning and not _is_returning_to_neutral:
				_is_returning_to_neutral = true
				
				# If within uncommitted range, take shortest path. Otherwise continue current direction.
				if _anim_time > 0.35 and _anim_time < 0.73:
					_return_direction = 1.0 if (0.53 - _anim_time) > 0.0 else -1.0
				else:
					# Continue in current playback direction (-1 for Left, 1 for Right)
					_return_direction = -1.0 if _turn_direction == 1.0 else 1.0
					
			if _is_returning_to_neutral:
				if _return_direction == 0.0:
					target_blend = 0.0
					target_scale = 0.0
				else:
					target_blend = _peak_blend
					var completion_speed = turn_stop_anim_speed * _linger_speed_mult
					target_scale = completion_speed * _return_direction
			else:
				target_blend = 0.0
				target_scale = 0.0
		
		_last_active_turn_state = current_state_name
	else:
		_is_returning_to_neutral = false
		_stop_timer = 0.0
		_last_active_turn_state = ""
		target_blend = 0.0
		target_scale = 0.0
		_is_turning = false
		_turn_direction = 0.0
		_return_direction = 0.0
		_peak_blend = 0.0
		
		# Allow the turn-in-place animation parameters to decay smoothly in the background
		# during the crossfade transition to walk/run instead of snapping instantly.
		if anim:
			_smoothed_turn_speed = 0.0

	# Accumulate animation time and evaluate RealTime boundary footstep triggers
	var prev_anim_time = _anim_time
	if _is_turning and target_scale != 0.0:
		_anim_time += delta * target_scale
		var unwrapped_anim_time = _anim_time
		
		# Wrap strictly since returning to neutral can cross boundaries now
		if _anim_time > 1.06:
			_anim_time -= 1.06
		elif _anim_time < 0.0:
			_anim_time += 1.06

		# RealTime Footstep Trigger Detection for turning
		var turn_cooldown = clamp(200.0 / max(abs(target_scale), 0.5), 80.0, 250.0)
		var crossed_turn_step = false
		
		if target_scale > 0.0:
			# Forward Playback (Turning Right)
			# Check crossing 1.06 (or loop wrap)
			if (prev_anim_time < 1.06 and unwrapped_anim_time >= 1.06) or (unwrapped_anim_time < prev_anim_time and prev_anim_time > 0.8):
				crossed_turn_step = true
			# Check crossing 0.53
			elif prev_anim_time < 0.53 and _anim_time >= 0.53:
				crossed_turn_step = true
		else:
			# Backward Playback (Turning Left)
			# Check crossing 0.00 (or loop wrap)
			if (prev_anim_time > 0.00 and unwrapped_anim_time <= 0.00) or (unwrapped_anim_time > prev_anim_time and prev_anim_time < 0.2):
				crossed_turn_step = true
			# Check crossing 0.53
			elif prev_anim_time > 0.53 and _anim_time <= 0.53:
				crossed_turn_step = true
				
		if crossed_turn_step:
			var now = Time.get_ticks_msec()
			if now - _last_step_time > turn_cooldown:
				_last_step_time = now
				SoundManager.play_3d("leon_footstep", self)



	# Check for 0.53 boundary crossing while returning to neutral
	if _is_returning_to_neutral:
		var crossed_neutral = false
		if target_scale > 0.0:
			if prev_anim_time < 0.53 and _anim_time >= 0.53:
				crossed_neutral = true
		elif target_scale < 0.0:
			if prev_anim_time > 0.53 and _anim_time <= 0.53:
				crossed_neutral = true
				
		if crossed_neutral:
			_anim_time = 0.53
			_return_direction = 0.0
			_trigger_turn_seek()

	# Smoothly update the blend amount in the AnimationTree for Idle
	var idle_lerp_speed = 25.0 if (current_state_name != "Quick_turn" and _last_active_turn_state == "Quick_turn") else 8.0
	var idle_lerp_weight = clampf(1.0 - exp(-idle_lerp_speed * delta), 0.0, 1.0)
	var current_blend = anim.get("parameters/Main/Idle/Pis/Blend2/blend_amount")
	var new_blend = 0.0
	if current_blend != null:
		new_blend = clampf(lerp(current_blend, target_blend, idle_lerp_weight), 0.0, 1.0)
		anim.set("parameters/Main/Idle/Pis/Blend2/blend_amount", new_blend)
		anim.set("parameters/Main/Idle/Pis/TimeScale/scale", target_scale)
		
	var current_blend_shot = anim.get("parameters/Main/Idle/Shotgun/Blend2/blend_amount")
	var new_blend_shot = 0.0
	if current_blend_shot != null:
		new_blend_shot = clampf(lerp(current_blend_shot, target_blend, idle_lerp_weight), 0.0, 1.0)
		anim.set("parameters/Main/Idle/Shotgun/Blend2/blend_amount", new_blend_shot)
		anim.set("parameters/Main/Idle/Shotgun/TimeScale/scale", target_scale)

	# Smoothly update the blend amount in the AnimationTree for QT
	var qt_lerp_speed = 8.0 if current_state_name == "Quick_turn" else 25.0
	var qt_lerp_weight = clampf(1.0 - exp(-qt_lerp_speed * delta), 0.0, 1.0)
	var current_blend_qt = anim.get("parameters/Main/QT/Pis/Blend2/blend_amount")
	var new_blend_qt = 0.0
	if current_blend_qt != null:
		new_blend_qt = clampf(lerp(current_blend_qt, target_blend, qt_lerp_weight), 0.0, 1.0)
		anim.set("parameters/Main/QT/Pis/Blend2/blend_amount", new_blend_qt)
		var qt_pis_scale = 1.5 if current_state_name == "Quick_turn" else target_scale
		anim.set("parameters/Main/QT/Pis/TimeScale/scale", qt_pis_scale)
		anim.set("parameters/Main/QT/Pis/UpperBlend/blend_amount", 1.0)
		
	var current_blend_qt_shot = anim.get("parameters/Main/QT/Shot/Blend2/blend_amount")
	var new_blend_qt_shot = 0.0
	if current_blend_qt_shot != null:
		new_blend_qt_shot = clampf(lerp(current_blend_qt_shot, target_blend, qt_lerp_weight), 0.0, 1.0)
		anim.set("parameters/Main/QT/Shot/Blend2/blend_amount", new_blend_qt_shot)
		var qt_shot_scale = 1.5 if current_state_name == "Quick_turn" else target_scale
		anim.set("parameters/Main/QT/Shot/TimeScale/scale", qt_shot_scale)
		anim.set("parameters/Main/QT/Shot/UpperBlend/blend_amount", 1.0)

	# Continuous frame-by-frame TimeSeek sync across both Idle and QT nodes
	# to guarantee zero phase offset or pose snap during crossfade transitions
	if _is_turning and target_scale != 0.0:
		var seek_paths = [
			"parameters/Main/Idle/Pis/TimeSeek/seek_request",
			"parameters/Main/Idle/Shotgun/TimeSeek/seek_request",
			"parameters/Main/QT/Pis/TimeSeek/seek_request",
			"parameters/Main/QT/Shot/TimeSeek/seek_request"
		]
		for spath in seek_paths:
			if anim.get(spath) != null:
				anim.set(spath, _anim_time)

	# Reset state variables when all active turn blends have faded out below 0.02
	if _is_turning:
		var max_current_blend = 0.0
		if current_blend != null:
			max_current_blend = max(max_current_blend, new_blend)
		if current_blend_shot != null:
			max_current_blend = max(max_current_blend, new_blend_shot)
		if current_blend_qt != null:
			max_current_blend = max(max_current_blend, new_blend_qt)
		if current_blend_qt_shot != null:
			max_current_blend = max(max_current_blend, new_blend_qt_shot)
			
		if max_current_blend < 0.02:
			_is_turning = false
			_turn_direction = 0.0
			_return_direction = 0.0
			_peak_blend = 0.0
			_anim_time = 0.53
			_last_active_scale = 1.0
			_last_speed_mult = 1.0
			_linger_speed_mult = 0.4
			_stop_timer = 0.0
			_is_returning_to_neutral = false
			_smoothed_turn_speed = 0.0

	_current_turn_anim_scale = target_scale if _is_turning else 0.0


func _trigger_turn_seek() -> void:
	if not anim:
		return
	print("[TurnSeek] Seeking walk_side to 0.53s")
	_anim_time = 0.53
	_turn_last_norm_pos = 0.50
	_last_step_time = 0
	_pending_stop_footstep = false
	var paths = [
		"parameters/Main/Idle/Pis/TimeSeek/seek_request",
		"parameters/Main/Idle/Shotgun/TimeSeek/seek_request",
		"parameters/Main/QT/Pis/TimeSeek/seek_request",
		"parameters/Main/QT/Shot/TimeSeek/seek_request"
	]
	for path in paths:
		if anim.get(path) != null:
			anim.set(path, 0.53)


func _on_gun_switched(_gun: Gun = null, _index: int = 0) -> void:
	sync_gun_animation_state()


var _aim_transition_node: AnimationNodeTransition = null
var _default_aim_transition_xfade: float = 0.2

func _get_aim_transition_node() -> AnimationNodeTransition:
	if _aim_transition_node != null:
		return _aim_transition_node
	if not anim or not anim.tree_root:
		return null
	var root_sm = anim.tree_root as AnimationNodeStateMachine
	if not root_sm or not root_sm.has_node("Main"):
		return null
	var main_sm = root_sm.get_node("Main") as AnimationNodeStateMachine
	if not main_sm or not main_sm.has_node("Aim"):
		return null
	var aim_sm = main_sm.get_node("Aim") as AnimationNodeStateMachine
	if not aim_sm or not aim_sm.has_node("BlendTree"):
		return null
	var aim_bt = aim_sm.get_node("BlendTree") as AnimationNodeBlendTree
	if not aim_bt or not aim_bt.has_node("Transition"):
		return null
	_aim_transition_node = aim_bt.get_node("Transition") as AnimationNodeTransition
	if _aim_transition_node:
		_default_aim_transition_xfade = _aim_transition_node.xfade_time
	return _aim_transition_node

func sync_gun_animation_state() -> void:
	if not anim or not gun_controller or not gun_controller.current_gun:
		return
	var gun = gun_controller.current_gun
	var gun_name = gun.get_gun_name()
	var is_pis = (gun_name == "Water pistol")
	var is_shot = (gun_name == "Water shotgun")
	var is_rifle = (gun_name == "Water sniper")
	
	# Idle conditions & playback
	anim.set("parameters/Main/Idle/conditions/pis", is_pis)
	anim.set("parameters/Main/Idle/conditions/shot", is_shot)
	anim.set("parameters/Main/Idle/conditions/rifle", is_rifle)
			
	# Run conditions & playback
	anim.set("parameters/Main/Run/conditions/pis", is_pis)
	anim.set("parameters/Main/Run/conditions/shot", not is_pis)
			
	# QT conditions
	anim.set("parameters/Main/QT/conditions/pis", is_pis)
	anim.set("parameters/Main/QT/conditions/shot", not is_pis)
	
	var main_pb = anim.get("parameters/Main/playback")
	var cur_main = String(main_pb.get_current_node()) if main_pb else ""
	
	# Aim transition (only request when weapon changes so active OneShot recoil is not reset every frame)
	var aim_req = "pis" if is_pis else ("shot" if is_shot else "rifle")
	var cur_aim_state = str(anim.get("parameters/Main/Aim/BlendTree/Transition/current_state"))
	var pending_aim_req = str(anim.get("parameters/Main/Aim/BlendTree/Transition/transition_request"))
	var aim_tr = _get_aim_transition_node()
	if cur_main != "Aim" and aim_tr and aim_tr.xfade_time != 0.0:
		aim_tr.xfade_time = 0.0
	if cur_aim_state != aim_req:
		if cur_main != "Aim" and not is_pis:
			anim.set("parameters/Main/Aim/BlendTree/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		if pending_aim_req != aim_req:
			anim.set("parameters/Main/Aim/BlendTree/Transition/transition_request", aim_req)
	else:
		if pending_aim_req != "" and pending_aim_req != aim_req:
			anim.set("parameters/Main/Aim/BlendTree/Transition/transition_request", "")
			pending_aim_req = ""
		if aim_tr and cur_main == "Aim" and pending_aim_req == "" and aim_tr.xfade_time != _default_aim_transition_xfade:
			aim_tr.xfade_time = _default_aim_transition_xfade
	
	# Verify active sub-state machine matches equipped weapon
	if not main_pb:
		return
	match cur_main:
		"Idle":
			var idle_pb = anim.get("parameters/Main/Idle/playback")
			if idle_pb:
				var target_idle = "Pis" if is_pis else ("Shotgun" if is_shot else "Rifle")
				var cur_idle = String(idle_pb.get_current_node())
				if cur_idle != target_idle and cur_idle != "":
					idle_pb.travel(target_idle)
		"Run":
			var run_pb = anim.get("parameters/Main/Run/playback")
			if run_pb:
				var target_run = "Pis" if is_pis else "Shot"
				var cur_run = String(run_pb.get_current_node())
				if cur_run != target_run and cur_run != "":
					run_pb.travel(target_run)
		"QT":
			var qt_pb = anim.get("parameters/Main/QT/playback")
			if qt_pb:
				var target_qt = "Pis" if is_pis else "Shot"
				var cur_qt = String(qt_pb.get_current_node())
				if cur_qt != target_qt and cur_qt != "":
					qt_pb.travel(target_qt)
		"Reload":
			if is_shot:
				var reload_pb = anim.get("parameters/Main/Reload/playback")
				if reload_pb:
					var cur_rel = String(reload_pb.get_current_node())
					if cur_rel == "Reload" or cur_rel == "Start":
						var reload_state = get_node_or_null("Statemachine/Reload")
						var target_rel: String = reload_state._shotgun_anim_target if (reload_state and "_shotgun_anim_target" in reload_state) else "Reload_Shotgun"
						reload_pb.start(target_rel, true)
