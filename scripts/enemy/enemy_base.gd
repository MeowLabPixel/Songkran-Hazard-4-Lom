## EnemyBase: root script for a Songkran Hazard 4 enemy (zombie).
class_name EnemyBase
extends CharacterBody3D

# ─── Signals ───────────────────────────────────────────────────────────────
signal health_changed(current_hp: float, max_hp: float)
signal enemy_defeated()
signal enemy_hit(hit_data: Dictionary)

# ─── Preloaded Resources ───────────────────────────────────────────────────
const HITBOX_SCALE_FIX_SCRIPT = preload("res://scripts/enemy/hitbox_scale_fix.gd")
const POWDER_PREP_SCENE = preload("res://Jomp_Folder/VFX_Water/VFX2/powder_attack_prep.tscn")
const TAKEDOWN_AURA_SHADER = preload("res://shaders/takedown_aura.gdshader")

# ─── Pooling & Lifecycle ───────────────────────────────────────────────────
var _life_id: int = 0

# ─── HP ────────────────────────────────────────────────────────────────────
var MAX_HP: float = 25.0
var current_hp: float = MAX_HP
var _second_chance_used: bool = false
var is_defeated: bool = false
var is_takedown_defeat: bool = false
var is_targeted_for_takedown: bool = false
var _takedown_defeat_failsafe_timer: float = 0.0
var _kill_registered: bool = false
var last_hit_zone: String = "body"
var attack_blocked: bool = false  # Set true to prevent this zombie from entering attack state
var last_attack_time: float = -100.0
var _last_rear_warning_time: float = -100.0

# ─── Drop Table ────────────────────────────────────────────────────────────
@export var drop_table: Array[Dictionary] = [
	{"item_type": "coin", "value": 1, "count_min": 2, "count_max": 4}
]

# ─── References ────────────────────────────────────────────────────────────
@onready var state_machine: EnemyStateMachine = $EnemyStateMachine
@export var anim_set: ZombieAnimSet
var anim_player: AnimationPlayer = null
var anim_tree: AnimationTree = null
var debug_label: Label3D = null
@export var show_debug_label: bool = false

@export_group("Voice Config")
@export_enum("Zombie Male", "Zombie Female") var voice_character: String = "Zombie Male"
@export var face_controller: ZombieFaceController
var custom_pitch_scale: float = 1.0
var _last_voice_gethit_time: float = -100.0
var _last_takedown_hit_time: float = -100.0

var next_idle_offset: float = -1.0
var guaranteed_grab_next_attack: bool = false
var selected_attack_type: String = ""
var last_normal_attack: String = ""

# ─── Idle Transition Configuration (MMeleeZom / FMeleeZom) ──────────────
const PARAM_IDLE_TRANSITION_REQ := "parameters/Zombie Idle/Transition/transition_request"
const PARAM_IDLE_TRANSITION_CUR := "parameters/Zombie Idle/Transition/current_state"
const DEFAULT_DANCE_VARIANTS: Array[String] = ["Idle_dance1", "Idle_dance2", "Idle_dance3", "Idle_dance4"]
const COMBAT_IDLE: String = "Idle_combat"
const MALE_DANCE_ORANGE: String = "Idle_dance4"
const MALE_DANCE_BLUE: String = "Idle_dance3"

var has_ever_hunted: bool = false
var _current_idle_variant: String = ""
var _assigned_dance: String = ""
var _dance_variants: Array[String] = []
var _has_idle_transition_cached: Variant = null
var _idle_variant_request_id: int = 0

var current_target: Node3D = null
var target_update_timer: float = 0.0

var _prep_particle_left: GPUParticles3D = null
var _prep_particle_right: GPUParticles3D = null
var _left_hand_attach: Node3D = null
var _right_hand_attach: Node3D = null
var _prep_particle_left_base_scale: Vector3 = Vector3.ONE
var _prep_particle_right_base_scale: Vector3 = Vector3.ONE

# ─── Procedural Animation Properties ───────────────────────────────────────
var last_y_rotation: float = 0.0
var _smoothed_turn_speed: float = 0.0
var _smoothed_angular_velocity: float = 0.0
@export var rotation_tilt_sensitivity: float = 2.0
@export var max_roll_angle: float = 15.0
@export var tilt_speed: float = 5.0

# ─── Hit Reaction Properties ───────────────────────────────────────────────
@export_group("Hit Reaction Stiffness")
@export var head_reaction_stiffness: float = 220.0
@export var body_reaction_stiffness: float = 260.0
@export var arms_reaction_stiffness: float = 220.0

@export_group("Attack Prep VFX")
@export var attack_prep_vfx_offset_left: Vector3 = Vector3(0.0, 0.0, 0.1)
@export var attack_prep_vfx_offset_right: Vector3 = Vector3(0.0, 0.0, 0.1)
@export var attack_prep_vfx_offset_grab: Vector3 = Vector3.ZERO
@export var attack_prep_velocity_lead: float = 0.15
@export var legs_reaction_stiffness: float = 260.0

@export_group("Hit Reaction Damping")
@export var head_reaction_damping: float = 10.0
@export var body_reaction_damping: float = 18.0
@export var arms_reaction_damping: float = 16.0
@export var legs_reaction_damping: float = 18.0

@export var head_reaction_force: float = 26.0
@export var body_reaction_force: float = -7.0
@export var arms_reaction_force: float = -14.0
@export var legs_reaction_force: float = -10.0
@export var legs_knockdown_dampening: float = 0.5

@export_group("Hit Reaction Randomness")
@export var force_randomness_min: float = 0.8
@export var force_randomness_max: float = 1.2
@export var side_offset_min: float = 0.3
@export var side_offset_max: float = 0.6

@export_group("Flipflop Eat Leg Feature")
@export var flipflop_slide_height: float = 0.35
@export var flipflop_slide_speed: float = 1.0
@export var flipflop_rot_x: float = 85.0
@export var flipflop_rot_z: float = 35.0
@export var flipflop_slide_duration: float = 0.8
@export var flipflop_blend_duration: float = 0.6
@export var flipflop_slide_depth: float = 0.06
@export var flipflop_min_height: float = 0.28
@export var flipflop_blend_min_height: float = 0.23
@export var flipflop_blend_min_depth: float = 0.03
@export var flipflop_blend_height_speed: float = 10.0
@export var flipflop_blend_depth_speed: float = 10.0
@export var flipflop_blend_rot_speed: float = 10.0
var rig: Node3D
var _walk_markers: Array[float] = [0.5, 1.0]
var _enemy_meshes: Array[MeshInstance3D] = []
var _left_hand_meshes: Array[MeshInstance3D] = []
var _right_hand_meshes: Array[MeshInstance3D] = []
var _body_meshes: Array[MeshInstance3D] = []
var _aura_overlays_active: bool = false
var _takedown_aura_alpha: float = 0.0
var _left_hand_aura_alpha: float = 0.0
var _right_hand_aura_alpha: float = 0.0
var _aura_fade_speed: float = 4.0

var _takedown_aura_material: ShaderMaterial = null
var _left_hand_aura_material: ShaderMaterial = null
var _right_hand_aura_material: ShaderMaterial = null
var _takedown_last_mask_dir: int = 0
var current_attack_type: String = ""
var last_hit_entered_act1: bool = false
var last_hit_was_lethal: bool = false
var _dead_walk_markers: Array[float] = [0.5, 1.0]
var _last_norm_pos: float = -1.0
var _last_step_time: int = 0

# ─── Act 3 Game Juice Variables ────────────────────────────────────────────
var _model_juice_tween: Tween = null
var _model_juice_shake_timer: float = 0.0
var _model_juice_shake_duration: float = 0.0
var _model_juice_shake_amp: float = 0.0
var _model_juice_shake_freq: float = 24.0
var _model_original_pos: Vector3 = Vector3.ZERO
var _model_original_scale: Vector3 = Vector3.ONE
var _has_stored_model_baseline: bool = false

@export_group("Foot IK")
@export var enable_foot_ik: bool = true
@export var foot_ik_max_distance: float = 20.0
var _foot_ik: SimpleFootIK = null

# ─── Performance Distance LOD ──────────────────────────────────────────────
@export_group("Performance LOD")
@export var enable_distance_lod: bool = true
@export var enable_on_demand_hitboxes: bool = true
@export var aim_hitbox_hold_duration: float = 2.0
@export var lod_near_distance: float = 28.0
@export var lod_far_distance: float = 55.0
@export var lod_mid_hitbox_interval: int = 3
@export var lod_far_hitbox_interval: int = 8
@export var lod_offscreen_anim_fade_duration: float = 0.6
@export var far_onscreen_anim_tick_interval: int = 4

var _hitbox_zones: Array = []
var _grab_hitboxes: Array = []
var _coarse_aim_proxy: Area3D = null
var _coarse_aim_proxy_shape: CollisionShape3D = null
var _full_hitboxes_active: bool = true
var _aim_hitbox_timer: float = 0.0
var _hit_reaction_active_timer: float = 0.0
var _nav_agent: NavigationAgent3D = null
var _lean_modifier: SkeletonModifier3D = null
var _head_look_modifier: SkeletonModifier3D = null
var _hit_reaction_modifier: SkeletonModifier3D = null
var _lod_tier: int = 0
var _lod_check_timer: float = 0.0
var _lod_phys_interval: int = 1
var _lod_phys_tick: int = 0
var _lod_proc_accum: float = 0.0
var _vis_notifier: VisibleOnScreenNotifier3D = null
var _is_on_screen: bool = true
var _anim_tree_orig_callback_mode: AnimationMixer.AnimationCallbackModeProcess = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
var _anim_playback: AnimationNodeStateMachinePlayback = null
var _offscreen_anim_fade: float = 0.0
var _far_anim_tick_counter: int = 0
var _far_anim_accum_delta: float = 0.0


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

func _find_anim_player() -> AnimationPlayer:
	var model := get_node_or_null("ZombieModel")
	if not model:
		push_error("[EnemyBase] ZombieModel node not found")
		return null
	# Check direct child first, then search whole subtree
	var ap := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if ap:
		return ap
	ap = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not ap:
		push_error("[EnemyBase] No AnimationPlayer found under ZombieModel")
	return ap

# ─── Ready ─────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Run after child EnemyStateMachine (_physics_process priority 0) so state velocity updates move on the same frame.
	process_physics_priority = 1
	if not face_controller:
		face_controller = get_node_or_null("ZombieFaceController") as ZombieFaceController
		if not face_controller:
			face_controller = find_child("ZombieFaceController", true, false) as ZombieFaceController
	# Choose a persistent randomized pitch modifier for this zombie instance's voice
	const PITCH_INCREMENTS = [1.0, 1.05, 1.10, 1.15]
	custom_pitch_scale = PITCH_INCREMENTS.pick_random()
	
	add_to_group("enemies")
	EnemyRegistry.register_enemy(self)
	MAX_HP = float(randi_range(8, 11))
	current_hp = MAX_HP
	is_takedown_defeat = false
	is_targeted_for_takedown = false
	if not anim_set:
		anim_set = ZombieAnimSet.new()
		push_warning("[EnemyBase] anim_set not assigned in Inspector — using defaults")
	anim_player = _find_anim_player()
	if anim_player:
		_walk_markers = _get_footstep_markers(anim_player, anim_set.walk_anim)
		_dead_walk_markers = _get_footstep_markers(anim_player, anim_set.dead_walk)
	anim_tree = get_node_or_null("ZombieModel/AnimationTree") as AnimationTree
	if not anim_tree:
		anim_tree = get_node_or_null("AnimationTree") as AnimationTree
	if anim_tree:
		_anim_tree_orig_callback_mode = anim_tree.callback_mode_process
		_anim_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	_setup_visibility_notifier()
	_lod_check_timer = randf_range(0.0, 0.2)
	_far_anim_tick_counter = randi() % maxi(far_onscreen_anim_tick_interval, 1)
	
	if anim_player and show_debug_label:
		print("[EnemyBase] AnimationPlayer found: %s" % anim_player.get_path())
		print("[EnemyBase] %d animations available" % anim_player.get_animation_list().size())
	_disable_attack_hitboxes()
	
	# ── Collision Setup ────────────────────────────────────────────────────────
	# Ensure the root CharacterBody3D is ONLY on Layer 3 (Enemies).
	# Specifically, we clear other layers (like Layer 14 / Hitboxes and Layer 1 / World) 
	# so the weapon raycast passes through the root body capsule to hit the actual hitbox areas.
	collision_layer = 0
	set_collision_layer_value(3, true)
	set_collision_mask_value(3, true)
	# Set Mask 2 (value 2) to ensure zombies collide with the player
	set_collision_mask_value(2, true)
	# Set Mask 5 (value 16) to ensure zombies collide with Anchalee (Follower)
	set_collision_mask_value(5, true)
	# Set Mask 1 (value 1) to ensure zombies collide with the environment/floor
	set_collision_mask_value(1, true)
	floor_snap_length = maxf(floor_snap_length, 0.5)


	# ── Navigation Avoidance Setup ─────────────────────────────────────────────
	var nav = get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	_nav_agent = nav
	if nav:
		nav.avoidance_enabled = false
		nav.radius = 0.5
		nav.neighbor_distance = 10.0
		nav.max_neighbors = 10
		nav.max_speed = 3.0
		nav.time_horizon_agents = 2.0 # They look 2 seconds ahead to steer earlier and smoother
		nav.velocity_computed.connect(_on_nav_velocity_computed)
		
	# ── Procedural Animation Modifiers Setup ───────────────────────────────────
	var skel = _find_skeleton(self)
	if skel:
		rig = skel.get_parent()
		var lean = EnemyLeanModifier.new()
		lean.enemy = self
		lean.name = "EnemyLeanModifier"
		skel.add_child(lean)
		_lean_modifier = lean
		
		var head = EnemyHeadLookAt.new()
		head.enemy = self
		head.name = "EnemyHeadLookAt"
		skel.add_child(head)
		_head_look_modifier = head

		var hit_react = EnemyHitReactionModifier.new()
		hit_react.enemy = self
		hit_react.name = "EnemyHitReactionModifier"
		_hit_reaction_modifier = hit_react
		
		# Copy inspector adjustable settings
		hit_react.head_stiffness = head_reaction_stiffness
		hit_react.head_damping = head_reaction_damping
		hit_react.head_force = head_reaction_force
		
		hit_react.body_stiffness = body_reaction_stiffness
		hit_react.body_damping = body_reaction_damping
		hit_react.body_force = body_reaction_force
		
		hit_react.arms_stiffness = arms_reaction_stiffness
		hit_react.arms_damping = arms_reaction_damping
		hit_react.arms_force = arms_reaction_force
		
		hit_react.legs_stiffness = legs_reaction_stiffness
		hit_react.legs_damping = legs_reaction_damping
		hit_react.legs_force = legs_reaction_force
		hit_react.legs_knockdown_dampening = legs_knockdown_dampening
		
		# Copy randomness settings
		hit_react.force_randomness_min = force_randomness_min
		hit_react.force_randomness_max = force_randomness_max
		hit_react.side_offset_min = side_offset_min
		hit_react.side_offset_max = side_offset_max
		
		# Copy flip-flop settings
		hit_react.flipflop_slide_height = flipflop_slide_height
		hit_react.flipflop_slide_speed = flipflop_slide_speed
		hit_react.flipflop_rot_x = flipflop_rot_x
		hit_react.flipflop_rot_z = flipflop_rot_z
		hit_react.flipflop_blend_duration = flipflop_blend_duration
		hit_react.flipflop_slide_duration = flipflop_slide_duration
		hit_react.flipflop_slide_depth = flipflop_slide_depth
		hit_react.flipflop_min_height = flipflop_min_height
		hit_react.flipflop_blend_min_height = flipflop_blend_min_height
		hit_react.flipflop_blend_min_depth = flipflop_blend_min_depth
		hit_react.flipflop_blend_height_speed = flipflop_blend_height_speed
		hit_react.flipflop_blend_depth_speed = flipflop_blend_depth_speed
		hit_react.flipflop_blend_rot_speed = flipflop_blend_rot_speed
		
		skel.add_child(hit_react)

		if enable_foot_ik:
			_foot_ik = SimpleFootIK.new()
			_foot_ik.name = "SimpleFootIK"
			_foot_ik.walk_pelvis_bob_scale = 0.675
			_foot_ik.walk_pelvis_bob_max = 0.0375
			add_child(_foot_ik)
			_foot_ik.setup(self, skel, hit_react)
	
	# Create debug label for state display
	if show_debug_label:
		debug_label = Label3D.new()
		debug_label.name = "DebugStateLabel"
		debug_label.position = Vector3(0, 2.3, 0) # Adjust height above the head
		debug_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		debug_label.no_depth_test = true # Visible through walls for debugging
		debug_label.font_size = 40
		debug_label.outline_size = 10
		debug_label.modulate = Color.YELLOW
		debug_label.outline_modulate = Color.BLACK
		add_child(debug_label)
	
	# Attach scale fix programmatically to GrabHitbox nodes to prevent Jolt Physics warnings
	var scale_fix_script = HITBOX_SCALE_FIX_SCRIPT
	for path in [
		"ZombieModel/rig_002/GeneralSkeleton/HitboxAttachChest/GrabHitbox",
		"ZombieModel/rig/GeneralSkeleton/HitboxAttachChest/GrabHitbox",
		"ZombieModel/rig_001/Skeleton3D/HitboxAttachChest/GrabHitbox",
		"All zombie fix/rig_001/Skeleton3D/HitboxAttachChest/GrabHitbox"
	]:
		var node = get_node_or_null(path)
		if node and node is Area3D:
			node.set_script(scale_fix_script)
			node.set_physics_process(true)
			if not _grab_hitboxes.has(node):
				_grab_hitboxes.append(node)

	# Cache all MeshInstance3Ds for shader effects and pre-classify hand/body meshes
	_find_meshes_recursive(self, _enemy_meshes)
	_left_hand_meshes.clear()
	_right_hand_meshes.clear()
	_body_meshes.clear()
	for mesh in _enemy_meshes:
		if _is_left_hand_mesh(mesh):
			_left_hand_meshes.append(mesh)
		elif _is_right_hand_mesh(mesh):
			_right_hand_meshes.append(mesh)
		else:
			_body_meshes.append(mesh)
	_setup_attack_prep_vfx()
	_setup_coarse_aim_proxy()

	state_machine.initialize("StateIdle")
	state_machine.state_changed.connect(_on_state_changed)
	if debug_label:
		debug_label.text = "State: %s" % state_machine.get_current_state_name()
	_sync_combat_and_aim_features(true)

func _disable_attack_hitboxes() -> void:
	for skel_base in [
		"ZombieModel/rig_002/GeneralSkeleton",
		"ZombieModel/rig_002/GeneralSkeleton",
		"ZombieModel/rig_002/GeneralSkeleton"
	]:
		for suffix in [
			"/HitboxAttachLeftHand/AttackHitbox",
			"/HitboxAttachRightHand/AttackHitbox",
		]:
			var hitbox := get_node_or_null(skel_base + suffix)
			if hitbox:
				hitbox.monitoring  = false
				hitbox.monitorable = false

# ─── HP / Damage ───────────────────────────────────────────────────────────
func take_hit(hit_data: Dictionary) -> void:
	_hit_reaction_active_timer = 1.5
	request_full_hitboxes()
	_wake_from_lod()
	last_hit_was_lethal = false
	last_hit_entered_act1 = false
	if is_defeated:
		var def_hit_type: String = hit_data.get("hit_type", "")
		if not visible or def_hit_type == "push":
			return
		var def_time_now = Time.get_ticks_msec() / 1000.0
		if def_time_now - _last_voice_gethit_time >= 0.05:
			_last_voice_gethit_time = def_time_now
			play_takedown_launch_voiceline(true)
			SoundManager.play_3d("zombie_melee_hit", self)
		trigger_impact_sway(false)
		var def_skel = _find_skeleton(self)
		if def_skel:
			var def_hit_mod = def_skel.get_node_or_null("EnemyHitReactionModifier")
			if def_hit_mod and def_hit_mod.has_method("trigger_bone_juice"):
				var def_zone = hit_data.get("hit_zone", "body")
				if def_zone in ["head", "left_foot", "left_leg", "right_foot", "right_leg"]:
					var def_hit_dir = hit_data.get("hit_direction", Vector3.ZERO)
					if def_hit_dir == Vector3.ZERO:
						var def_players = get_tree().get_nodes_in_group("player")
						if def_players.size() > 0:
							def_hit_dir = (hit_data.get("position", global_position) - def_players[0].global_position).normalized()
						else:
							def_hit_dir = -global_transform.basis.z
					def_hit_mod.trigger_bone_juice(def_zone, def_hit_dir, 0.35, 1.15, 1.175, 0.0, 30.0)
		if face_controller:
			var def_hit_z = String(hit_data.get("hit_zone", "")).to_lower()
			face_controller.notify_hit(2.0 if def_hit_z == "head" else 1.0)
		enemy_hit.emit(hit_data)
		return
	has_ever_hunted = true
	update_idle_variant()
	if is_takedown_defeat:
		var is_actively_launching = false
		if state_machine and state_machine.current_state:
			var curr_name = state_machine.current_state.name
			if curr_name == "StateKnockdown":
				var kd = state_machine.current_state as StateKnockdown
				if kd and kd._phase == StateKnockdown.Phase.ACT3:
					is_actively_launching = true
			elif curr_name == "StateTakedownable":
				var td = state_machine.current_state as StateTakedownable
				if td and td.takedown_triggered:
					is_actively_launching = true
		if is_actively_launching and _takedown_defeat_failsafe_timer < 2.5:
			return
		else:
			# Stale takedown defeat: resolve defeat immediately
			_trigger_defeat()
			return
		
	var time_now = Time.get_ticks_msec() / 1000.0
	var hit_type_check: String = hit_data.get("hit_type", "")
	if hit_type_check in ["takedown", "takedown_splash"]:
		if time_now - _last_takedown_hit_time < 0.5:
			return
		_last_takedown_hit_time = time_now

	# Play pain voiceline and hit SFX for non-takedown hits (takedowns use dedicated ZombieGetHitTakedown SFX)
	if time_now - _last_voice_gethit_time >= 0.05:
		_last_voice_gethit_time = time_now
		if hit_type_check not in ["takedown", "takedown_splash"]:
			play_takedown_launch_voiceline()
			SoundManager.play_3d("zombie_melee_hit", self)


	if show_debug_label:
		print("[EnemyBase] take_hit — zone:'%s' dmg:%d state:%s hp:%d" % [
			hit_data.get("hit_zone", "?"),
			hit_data.get("damage", 0),
			state_machine.get_current_state_name(),
			current_hp
		])
	
	# Trigger procedural hit impact sway
	var is_takedown = (hit_data.get("hit_type") in ["takedown", "takedown_splash", "shotgun_takedown", "shotgun_special_takedown"] or 
					   (state_machine and state_machine.current_state and state_machine.current_state.name == "StateTakedownable"))
	trigger_impact_sway(is_takedown)

	# Trigger Act 1 localized Bone Juice (Pop, Squash-and-Stretch, Shake)
	var skel = _find_skeleton(self)
	if skel:
		var hit_reaction_modifier = skel.get_node_or_null("EnemyHitReactionModifier")
		if hit_reaction_modifier and hit_reaction_modifier.has_method("trigger_bone_juice"):
			if not is_takedown and hit_type_check not in ["takedown", "takedown_splash"]:
				var zone = hit_data.get("hit_zone", "body")
				if zone in ["head", "left_foot", "left_leg", "right_foot", "right_leg"]:
					var hit_dir = hit_data.get("hit_direction", Vector3.ZERO)
					if hit_dir == Vector3.ZERO:
						var players = get_tree().get_nodes_in_group("player")
						if players.size() > 0:
							hit_dir = (hit_data.get("position", global_position) - players[0].global_position).normalized()
						else:
							hit_dir = -global_transform.basis.z
					# 50% effects of Act 2 (Micro-shake disabled as requested)
					hit_reaction_modifier.trigger_bone_juice(zone, hit_dir, 0.35, 1.15, 1.175, 0.0, 30.0)



	if face_controller:
		var hit_z = String(hit_data.get("hit_zone", "")).to_lower()
		var hit_t = String(hit_data.get("hit_type", "")).to_lower()
		var duration = 1.0
		if hit_t in ["takedown", "takedown_splash"] or is_takedown:
			duration = 2.5
		elif hit_z == "head":
			duration = 2.0
		face_controller.notify_hit(duration)

	# Set hit_getup to true if hit during vulnerable getup block
	var is_vulnerable_getup = false
	if state_machine:
		var hunt = state_machine._states.get("StateHunt")
		if hunt and state_machine.current_state == hunt and hunt.has_method("is_in_vulnerable_getup") and hunt.is_in_vulnerable_getup():
			is_vulnerable_getup = true
	
	if is_vulnerable_getup and anim_tree:
		if "parameters/hit/Getup_End/conditions/hit_getup" in anim_tree:
			anim_tree.set("parameters/hit/Getup_End/conditions/hit_getup", true)
		if "parameters/hit/hit_takedown/conditions/hit_getup" in anim_tree:
			anim_tree.set("parameters/hit/hit_takedown/conditions/hit_getup", true)

	var dmg: float = float(hit_data.get("damage", 1.0))
	var zone: String = hit_data.get("hit_zone", "body")
	var hit_type: String = hit_data.get("hit_type", "")
	last_hit_zone = zone

	# Apply zone multiplier only for gunshots
	if hit_type != "takedown" and hit_type != "takedown_splash" and hit_type != "push":
		if zone == "head":
			var head_mult = float(hit_data.get("head_multiplier", 1.2))
			dmg *= head_mult
		else:
			var body_mult = float(hit_data.get("body_multiplier", 1.0))
			dmg *= body_mult

	# Casual Mode Tuning: 50% increased damage dealt to enemies
	if get_tree().root.has_node("GameManager"):
		var gm = get_tree().root.get_node("GameManager")
		if gm.difficulty == gm.Difficulty.CASUAL:
			dmg *= 1.5

	var new_hp: float = current_hp - dmg

	if new_hp <= 0 and not _second_chance_used:
		new_hp = 1.0
		_second_chance_used = true
		_on_second_chance_triggered()

	current_hp = clampf(new_hp, 0.0, MAX_HP)
	health_changed.emit(current_hp, MAX_HP)
	enemy_hit.emit(hit_data)
	state_machine.handle_hit(hit_data)

	if current_hp <= 0:
		last_hit_was_lethal = true

		# Pop +1 kill UI and register kill immediately upon hitting 0 HP
		if not _kill_registered:
			_kill_registered = true
			var death_life = _life_id
			var is_tk = hit_type in ["takedown", "takedown_splash", "shotgun_takedown", "shotgun_special_takedown"]
			var spawn_pos = _get_zone_bone_position(last_hit_zone)
			call_deferred("_trigger_kill_ui", spawn_pos, is_tk, death_life)

		var will_launch = false
		if hit_type in ["takedown", "takedown_splash", "shotgun_takedown", "shotgun_special_takedown"]:
			will_launch = true
		elif state_machine and state_machine.current_state:
			var curr = state_machine.current_state
			if curr.name == "StateKnockdown":
				var kd = curr as StateKnockdown
				if kd and kd._phase == StateKnockdown.Phase.ACT3:
					will_launch = true
			elif curr.name == "StateTakedownable":
				var td = curr as StateTakedownable
				if td and td.takedown_triggered:
					will_launch = true
				
		if will_launch:
			is_takedown_defeat = true
			if state_machine and state_machine.current_state:
				var curr_name = state_machine.current_state.name
				if curr_name != "StateKnockdown" and curr_name != "StateTakedownable":
					var kd = state_machine._states.get("StateKnockdown") as StateKnockdown
					if kd:
						kd.knockdown_mode = "SPECIAL_SHOTGUN" if hit_type == "shotgun_special_takedown" else "NORMAL"
						kd.stun_type = "head" if hit_type == "shotgun_special_takedown" else hit_data.get("hit_zone", "head")
						kd.skip_act3 = false
						state_machine.transition_to("StateKnockdown")
		else:
			_trigger_defeat()

var _shotgun_pellet_accum: int = 0
var _shotgun_pellet_expire_msec: int = 0

func reset_shotgun_pellet_accum() -> void:
	_shotgun_pellet_accum = 0
	_shotgun_pellet_expire_msec = 0

func accumulate_shotgun_pellets(new_pellets: int, window_sec: float) -> int:
	if is_defeated or current_hp <= 0:
		reset_shotgun_pellet_accum()
		return new_pellets
	var curr_name: String = state_machine.current_state.name if (state_machine and state_machine.current_state) else ""
	if curr_name in ["StateKnockdown", "StateGetUp", "StateDefeated", "StateTakedownable"]:
		reset_shotgun_pellet_accum()
		return new_pellets
	var now: int = Time.get_ticks_msec()
	var in_hit_anim: bool = curr_name in ["StateHit", "StateHitPush"]
	if now > _shotgun_pellet_expire_msec and not in_hit_anim:
		_shotgun_pellet_accum = 0
	_shotgun_pellet_accum += new_pellets
	_shotgun_pellet_expire_msec = now + int(maxf(window_sec, 0.0) * 1000.0)
	return _shotgun_pellet_accum

func _on_second_chance_triggered() -> void:
	if show_debug_label:
		print("[EnemyBase] Second chance triggered!")

func _trigger_defeat() -> void:
	if is_defeated:
		return
	reset_shotgun_pellet_accum()
	is_defeated = true
	is_takedown_defeat = false
	_takedown_defeat_failsafe_timer = 0.0
	last_hit_was_lethal = true
	custom_pitch_scale = 1.0
	state_machine.transition_to("StateDefeated")
	enemy_defeated.emit()
	EnemyRegistry.notify_enemy_defeated(self)
	
	var is_game_over = false
	if get_tree().root.has_node("GameManager"):
		is_game_over = get_tree().root.get_node("GameManager").is_game_ended
		
	if not is_game_over:
		# Time-slice drops and kill UI to prevent 1-frame spikes on defeat
		var death_life = _life_id
		var drop_pos = global_position
		call_deferred("_spawn_drops_at", drop_pos, death_life)
		
		if not _kill_registered:
			_kill_registered = true
			var spawn_pos = _get_zone_bone_position(last_hit_zone)
			call_deferred("_trigger_kill_ui", spawn_pos, is_takedown_defeat, death_life)
	else:
		_check_stop_combat_music()

func _spawn_drops_at(pos: Vector3, expected_life: int) -> void:
	if expected_life != _life_id or not is_inside_tree():
		return
	var parent: Node = get_tree().current_scene
	for entry in drop_table:
		var item_type: String = entry.get("item_type", "coin")
		var value: int = entry.get("value", 1)
		var count: int = randi_range(entry.get("count_min", 1), entry.get("count_max", 1))
		for i in count:
			ItemPickup.instantiate_drop(parent, pos, item_type, value)

	# Randomly drop a bottle (30% chance)
	if randf() < 0.30:
		ItemPickup.instantiate_drop(parent, pos, "bottle", 1)

func _trigger_kill_ui(spawn_pos: Vector3, is_takedown: bool, expected_life: int) -> void:
	if expected_life != _life_id or not is_inside_tree():
		return
	var ui = get_tree().get_first_node_in_group("player_ui")
	if ui and ui.has_method("spawn_kill_projectile"):
		ui.spawn_kill_projectile(spawn_pos)
	if get_tree().root.has_node("GameManager"):
		get_tree().root.get_node("GameManager").register_kill(is_takedown)

func open_hitboxes() -> void:
	if state_machine.has_method("open_hitboxes"):
		state_machine.open_hitboxes()

func close_hitboxes() -> void:
	if state_machine.has_method("close_hitboxes"):
		state_machine.close_hitboxes()

func _spawn_drops() -> void:
	_spawn_drops_at(global_position, _life_id)

func is_takedownable() -> bool:
	if is_defeated:
		return false
	if not state_machine:
		return false
	var current_state = state_machine.current_state
	if current_state == state_machine._states.get("StateTakedownable"):
		return current_state.is_takedown_window_active() if current_state.has_method("is_takedown_window_active") else true
	return false

func trigger_takedown() -> void:
	if not state_machine:
		return
	var td = state_machine._states.get("StateTakedownable")
	if td:
		td.trigger_takedown()

func reset_getup_conditions() -> void:
	if not anim_tree:
		return
	for param in [
		"parameters/hit/Getup_End/conditions/act2_skip",
		"parameters/hit/Getup_End/conditions/hit_getup",
		"parameters/hit/hit_takedown/conditions/hit_getup",
		"parameters/hit/Getup_End/conditions/idle_block"
	]:
		if param in anim_tree:
			anim_tree.set(param, false)
			if show_debug_label:
				print("[EnemyBase debug] Resetting parameter: %s to %s" % [param, anim_tree.get(param)])

func has_idle_transition_node() -> bool:
	if _has_idle_transition_cached != null:
		return _has_idle_transition_cached
	if not anim_tree:
		anim_tree = get_node_or_null("ZombieModel/AnimationTree") as AnimationTree
		if not anim_tree:
			anim_tree = get_node_or_null("AnimationTree") as AnimationTree
	if not anim_tree:
		_has_idle_transition_cached = false
		return false
	_has_idle_transition_cached = (PARAM_IDLE_TRANSITION_REQ in anim_tree)
	if _has_idle_transition_cached:
		_cache_dance_variants()
	return _has_idle_transition_cached

func _cache_dance_variants() -> void:
	_dance_variants.clear()
	if anim_tree and anim_tree.tree_root is AnimationNodeStateMachine:
		var root_sm := anim_tree.tree_root as AnimationNodeStateMachine
		var idle_state_name: String = anim_set.idle if anim_set else "Zombie Idle"
		if root_sm.has_node(idle_state_name):
			var idle_node := root_sm.get_node(idle_state_name)
			if idle_node is AnimationNodeBlendTree:
				var bt := idle_node as AnimationNodeBlendTree
				if bt.has_node("Transition"):
					var trans := bt.get_node("Transition")
					if trans is AnimationNodeTransition:
						var trans_node := trans as AnimationNodeTransition
						for i in range(trans_node.get_input_count()):
							var input_name: String = String(trans_node.get_input_name(i))
							if input_name != "" and input_name != COMBAT_IDLE:
								_dance_variants.append(input_name)
	if _dance_variants.is_empty():
		_dance_variants = DEFAULT_DANCE_VARIANTS.duplicate()

func update_idle_variant(force_repick: bool = false) -> void:
	if not has_idle_transition_node():
		return
	if is_defeated:
		return
	
	var player = EnemyRegistry.get_player()
	var player_dead: bool = (player != null and player.has_method("is_dead") and player.is_dead())
	
	var target_variant: String = ""
	if player_dead:
		# Rule 3: Celebrate dance when player is defeated
		if _current_idle_variant == "" or _current_idle_variant == COMBAT_IDLE or force_repick:
			target_variant = _get_or_pick_dance(force_repick)
		else:
			target_variant = _current_idle_variant
	elif has_ever_hunted or EnemyRegistry.is_in_combat(self):
		# Rule 2: In-combat / already hunted -> Idle_combat
		target_variant = COMBAT_IDLE
	else:
		# Rule 1: Before ever hunting / pre-combat -> Pick random dance
		target_variant = _get_or_pick_dance(force_repick)
	
	if target_variant != "" and (target_variant != _current_idle_variant or force_repick):
		_idle_variant_request_id += 1
		var req_id: int = _idle_variant_request_id
		if target_variant in _dance_variants and _current_idle_variant != COMBAT_IDLE:
			# Queue Idle_combat first via transition_request so AnimationTree blends into the dance cleanly.
			_apply_idle_transition(COMBAT_IDLE)
			if show_debug_label:
				print("[%s] Queueing idle via %s before %s" % [name, COMBAT_IDLE, target_variant])
			var tree := get_tree()
			if tree:
				var life_id_snapshot: int = _life_id
				tree.process_frame.connect(func():
					if not is_instance_valid(self) or not is_instance_valid(anim_tree):
						return
					if _life_id != life_id_snapshot or _idle_variant_request_id != req_id or is_defeated:
						return
					_apply_idle_transition(target_variant)
					if show_debug_label:
						print("[%s] Transitioned idle to: %s" % [name, target_variant])
				, CONNECT_ONE_SHOT)
		else:
			_apply_idle_transition(target_variant)
			if show_debug_label:
				print("[%s] Transitioned idle to: %s" % [name, target_variant])

func _apply_idle_transition(target_variant: String) -> void:
	var cur_state := String(anim_tree.get(PARAM_IDLE_TRANSITION_CUR)) if PARAM_IDLE_TRANSITION_CUR in anim_tree else _current_idle_variant
	var is_male_zom := _dance_variants.size() == 4 and not _dance_variants.has("Idle_dance5")
	if is_male_zom and target_variant == COMBAT_IDLE and (_current_idle_variant == MALE_DANCE_ORANGE or cur_state == MALE_DANCE_ORANGE) and _dance_variants.has(MALE_DANCE_BLUE):
		# MMeleeZom workaround: route Dance Orange -> Dance Blue -> Idle_combat immediately to avoid leg/back lean artifact
		anim_tree.set(PARAM_IDLE_TRANSITION_REQ, MALE_DANCE_BLUE)
		anim_tree.advance(0.0)
	_current_idle_variant = target_variant
	anim_tree.set(PARAM_IDLE_TRANSITION_REQ, target_variant)

func _get_or_pick_dance(force_new: bool = false) -> String:
	var pool: Array[String] = _dance_variants if not _dance_variants.is_empty() else DEFAULT_DANCE_VARIANTS
	if force_new or _assigned_dance == "":
		var candidates = pool.filter(func(d): return d != _assigned_dance)
		if candidates.size() > 0:
			_assigned_dance = candidates.pick_random()
		else:
			_assigned_dance = pool.pick_random()
	return _assigned_dance

func _on_state_changed(old_state: String, new_state: String) -> void:
	if new_state in ["StateHunt", "StateAttack", "StateStun", "StateKnockdown", "StateHitPush", "StateTakedownable", "StateGetUp"]:
		_wake_from_lod()
		has_ever_hunted = true
		EnemyRegistry.set_in_combat(self, true)
		update_idle_variant()
	elif new_state in ["StateIdle", "StateDefeated"]:
		EnemyRegistry.set_in_combat(self, false)

	_sync_combat_and_aim_features(true)

	if show_debug_label:
		print("[EnemyBase] State: %s → %s  |  HP: %d/%d" % [old_state, new_state, current_hp, MAX_HP])
	if debug_label:
		debug_label.text = "State: %s\n(%s → %s)" % [new_state, old_state, new_state]

func _find_meshes_recursive(node: Node, meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		meshes.append(node)
	for child in node.get_children():
		_find_meshes_recursive(child, meshes)

func _update_aura_overlays(delta: float) -> void:
	# 1. Update targets based on current state
	var target_takedown = 0.0
	if state_machine:
		var td = state_machine._states.get("StateTakedownable")
		if td and state_machine.current_state == td:
			target_takedown = 1.0
			if td.stun_type == "head":
				_takedown_last_mask_dir = 1 # Upper half only
			else:
				_takedown_last_mask_dir = 2 # Lower half only (foot/leg shots)
	
	var active_attack = get_active_attack_type()
	var target_left = 1.0 if (active_attack == "attack_2" or active_attack == "attack_grab") else 0.0
	var target_right = 1.0 if (active_attack == "attack_1" or active_attack == "attack_grab") else 0.0

	# Fast O(1) early-out when no aura is active or fading
	if target_takedown == 0.0 and target_left == 0.0 and target_right == 0.0 \
			and _takedown_aura_alpha == 0.0 and _left_hand_aura_alpha == 0.0 and _right_hand_aura_alpha == 0.0 \
			and not _aura_overlays_active:
		return
	
	# 2. Interpolate alphas
	_takedown_aura_alpha = move_toward(_takedown_aura_alpha, target_takedown, delta * _aura_fade_speed)
	_left_hand_aura_alpha = move_toward(_left_hand_aura_alpha, target_left, delta * _aura_fade_speed)
	_right_hand_aura_alpha = move_toward(_right_hand_aura_alpha, target_right, delta * _aura_fade_speed)
	
	# 3. Create materials on demand
	var shader = TAKEDOWN_AURA_SHADER
	if _takedown_aura_alpha > 0.0 and not _takedown_aura_material:
		_takedown_aura_material = ShaderMaterial.new()
		_takedown_aura_material.shader = shader
		_takedown_aura_material.set_shader_parameter("pink_color", Color(1.0, 1.0, 1.0, 1.0))
		_takedown_aura_material.set_shader_parameter("blue_color", Color(0.8, 0.85, 0.95, 1.0))
		# Make it a little bit smaller (user requested)
		_takedown_aura_material.set_shader_parameter("aura_scale", 0.025)
	if _left_hand_aura_alpha > 0.0 and not _left_hand_aura_material:
		_left_hand_aura_material = ShaderMaterial.new()
		_left_hand_aura_material.shader = shader
		_left_hand_aura_material.set_shader_parameter("pink_color", Color(1.0, 0.07, 0.57, 1.0))
		_left_hand_aura_material.set_shader_parameter("blue_color", Color(0.0, 0.75, 1.0, 1.0))
	if _right_hand_aura_alpha > 0.0 and not _right_hand_aura_material:
		_right_hand_aura_material = ShaderMaterial.new()
		_right_hand_aura_material.shader = shader
		_right_hand_aura_material.set_shader_parameter("pink_color", Color(1.0, 0.07, 0.57, 1.0))
		_right_hand_aura_material.set_shader_parameter("blue_color", Color(0.0, 0.75, 1.0, 1.0))
			
	# Update Shader uniform alpha values
	if _takedown_aura_material:
		_takedown_aura_material.set_shader_parameter("alpha_val", _takedown_aura_alpha)
		_takedown_aura_material.set_shader_parameter("mask_direction", _takedown_last_mask_dir)
	if _left_hand_aura_material:
		_left_hand_aura_material.set_shader_parameter("alpha_val", _left_hand_aura_alpha)
	if _right_hand_aura_material:
		_right_hand_aura_material.set_shader_parameter("alpha_val", _right_hand_aura_alpha)
		
	# 4. Assign overlays using pre-classified mesh lists and only write when changed
	var desired_left: Material = _takedown_aura_material if _takedown_aura_alpha > 0.0 else (_left_hand_aura_material if _left_hand_aura_alpha > 0.0 else null)
	var desired_right: Material = _takedown_aura_material if _takedown_aura_alpha > 0.0 else (_right_hand_aura_material if _right_hand_aura_alpha > 0.0 else null)
	var desired_body: Material = _takedown_aura_material if _takedown_aura_alpha > 0.0 else null

	for mesh in _left_hand_meshes:
		if is_instance_valid(mesh) and mesh.material_overlay != desired_left:
			mesh.material_overlay = desired_left
	for mesh in _right_hand_meshes:
		if is_instance_valid(mesh) and mesh.material_overlay != desired_right:
			mesh.material_overlay = desired_right
	for mesh in _body_meshes:
		if is_instance_valid(mesh) and mesh.material_overlay != desired_body:
			mesh.material_overlay = desired_body

	_aura_overlays_active = (desired_left != null or desired_right != null or desired_body != null)

func get_active_attack_type() -> String:
	# If in StateAttack, check current_attack_type
	if state_machine and state_machine.current_state and state_machine.current_state.name == "StateAttack":
		return current_attack_type
	
	# If preparing (has token in StateHunt)
	if typeof(AttackTokenManager) != TYPE_NIL:
		if AttackTokenManager.has_grab_token(self):
			return "attack_grab"
		if AttackTokenManager.has_token(self):
			return selected_attack_type
		
	return ""

func _is_left_hand_mesh(mesh: MeshInstance3D) -> bool:
	var name_lower = mesh.name.to_lower()
	return "left_hand" in name_lower or "left_ hand" in name_lower

func _is_right_hand_mesh(mesh: MeshInstance3D) -> bool:
	var name_lower = mesh.name.to_lower()
	return "right_hand" in name_lower or "right_ hand" in name_lower

func _setup_attack_prep_vfx() -> void:
	var prep_scene = POWDER_PREP_SCENE
	if not prep_scene:
		return
		
	var left_attach: Node = null
	var right_attach: Node = null
	
	for skel_path in [
		"ZombieModel/rig_001/Skeleton3D",
		"ZombieModel/rig/Skeleton3D",
		"ZombieModel/rig_002/Skeleton3D",
		"ZombieModel/rig/GeneralSkeleton",
		"ZombieModel/rig_002/GeneralSkeleton",
		"All zombie fix/rig_001/Skeleton3D"
	]:
		var skel_node = get_node_or_null(skel_path)
		if skel_node:
			if not left_attach:
				left_attach = skel_node.get_node_or_null("HitboxAttachLeftHand")
			if not right_attach:
				right_attach = skel_node.get_node_or_null("HitboxAttachRightHand")
			if left_attach and right_attach:
				break
				
	if not left_attach:
		left_attach = find_child("HitboxAttachLeftHand", true, false)
			
	if not right_attach:
		right_attach = find_child("HitboxAttachRightHand", true, false)
			
	_left_hand_attach = left_attach as Node3D
	_right_hand_attach = right_attach as Node3D

	if left_attach:
		_prep_particle_left = prep_scene.instantiate() as GPUParticles3D
		_prep_particle_left_base_scale = _prep_particle_left.scale
		_prep_particle_left.top_level = true
		_set_particle_tree_emitting(_prep_particle_left, false)
		if _prep_particle_left.process_material:
			_prep_particle_left.process_material = _prep_particle_left.process_material.duplicate()
			if _prep_particle_left.process_material is ParticleProcessMaterial:
				_prep_particle_left.process_material.gravity.x = 1.0 # Left hand: 1.0 x
			elif _prep_particle_left.process_material is ShaderMaterial:
				var grav = _prep_particle_left.process_material.get_shader_parameter("gravity")
				if grav == null: grav = Vector3.ZERO
				grav.x = 1.0
				_prep_particle_left.process_material.set_shader_parameter("gravity", grav)
		left_attach.add_child(_prep_particle_left)
		
	if right_attach:
		_prep_particle_right = prep_scene.instantiate() as GPUParticles3D
		_prep_particle_right_base_scale = _prep_particle_right.scale
		_prep_particle_right.top_level = true
		_set_particle_tree_emitting(_prep_particle_right, false)
		if _prep_particle_right.process_material:
			_prep_particle_right.process_material = _prep_particle_right.process_material.duplicate()
			if _prep_particle_right.process_material is ParticleProcessMaterial:
				_prep_particle_right.process_material.gravity.x = -1.0 # Right hand: -1.0 x
			elif _prep_particle_right.process_material is ShaderMaterial:
				var grav = _prep_particle_right.process_material.get_shader_parameter("gravity")
				if grav == null: grav = Vector3.ZERO
				grav.x = -1.0
				_prep_particle_right.process_material.set_shader_parameter("gravity", grav)
		right_attach.add_child(_prep_particle_right)

func _set_particle_tree_node_emitting(node: GPUParticles3D, is_emitting: bool) -> void:
	if "is_active" in node:
		node.is_active = is_emitting
	elif node.emitting != is_emitting:
		node.emitting = is_emitting

func _set_particle_tree_emitting(root_p: GPUParticles3D, is_emitting: bool) -> void:
	if not root_p or not is_instance_valid(root_p):
		return
	
	# Identify all nodes that act as sub-emitters so we do not manually force their emission
	var sub_emitters: Dictionary = {}
	if root_p.sub_emitter != null and not root_p.sub_emitter.is_empty():
		var target = root_p.get_node_or_null(root_p.sub_emitter)
		if target: sub_emitters[target] = true
	for child in root_p.find_children("*", "GPUParticles3D", true, false):
		if child is GPUParticles3D and child.sub_emitter != null and not child.sub_emitter.is_empty():
			var target = child.get_node_or_null(child.sub_emitter)
			if target: sub_emitters[target] = true

	_set_particle_tree_node_emitting(root_p, is_emitting)
	for child in root_p.find_children("*", "GPUParticles3D", true, false):
		if child is GPUParticles3D and not sub_emitters.has(child):
			_set_particle_tree_node_emitting(child, is_emitting)



func _update_attack_prep_vfx() -> void:
	if is_defeated or is_takedown_defeat:
		_set_particle_tree_emitting(_prep_particle_left, false)
		_set_particle_tree_emitting(_prep_particle_right, false)
		return
		
	var active_attack = get_active_attack_type()
	var is_grabbing: bool = false
	if state_machine:
		if state_machine.is_grabbing_player():
			is_grabbing = true
		elif state_machine.current_state and state_machine.current_state.name == "StateAttack":
			var sa = state_machine.current_state as StateAttack
			if sa and sa._phase in [StateAttack.Phase.GRAB_REACHING, StateAttack.Phase.GRAB_HOLDING, StateAttack.Phase.GRAB_RESOLVING]:
				is_grabbing = true

	var emit_left = (active_attack == "attack_2" or active_attack == "attack_grab")
	var emit_right = (active_attack == "attack_1" or active_attack == "attack_grab")
	
	_set_particle_tree_emitting(_prep_particle_left, emit_left)
	_set_particle_tree_emitting(_prep_particle_right, emit_right)

	var char_basis = global_basis.orthonormalized()
	var vel_lead = (velocity * attack_prep_velocity_lead) if not is_grabbing else Vector3.ZERO
	var offset_left = attack_prep_vfx_offset_grab if is_grabbing else attack_prep_vfx_offset_left
	var offset_right = attack_prep_vfx_offset_grab if is_grabbing else attack_prep_vfx_offset_right
	
	if _left_hand_attach and is_instance_valid(_left_hand_attach) and _prep_particle_left and is_instance_valid(_prep_particle_left):
		var target_pos = _left_hand_attach.global_position + (char_basis * offset_left) + vel_lead
		_prep_particle_left.global_position = target_pos
		_prep_particle_left.global_basis = char_basis.scaled(_prep_particle_left_base_scale)

	if _right_hand_attach and is_instance_valid(_right_hand_attach) and _prep_particle_right and is_instance_valid(_prep_particle_right):
		var target_pos = _right_hand_attach.global_position + (char_basis * offset_right) + vel_lead
		_prep_particle_right.global_position = target_pos
		_prep_particle_right.global_basis = char_basis.scaled(_prep_particle_right_base_scale)

# ─── Navigation ────────────────────────────────────────────────────────────
func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	# Only apply avoidance horizontal velocity when the zombie is actively hunting.
	# EnemyBase._step_character_movement() runs gravity and move_and_slide().
	if not state_machine or not state_machine.current_state:
		return
	if state_machine.current_state.name != "StateHunt":
		return
	if state_machine.current_state.is_movement_blocked():
		return
	
	# Restrict physical movement strictly to the forward/backward direction they are currently facing
	var forward_dir := -global_transform.basis.z.normalized()
	
	# Determine if we are backing up/fleeing
	var is_fleeing := false
	var current_state = state_machine.current_state
	if current_state.get("_is_fleeing") or current_state.get("_is_fleeing_grab"):
		is_fleeing = true
		
	var move_vector := -forward_dir if is_fleeing else forward_dir

	# Compute desired movement speed from safe_velocity without zeroing on lateral steering
	var move_speed := Vector2(safe_velocity.x, safe_velocity.z).length()
	var forward_dot := safe_velocity.dot(move_vector)
	if forward_dot < -0.2 and not is_fleeing:
		move_speed = 0.0
	var target_vel := move_vector * move_speed

	velocity.x = move_toward(velocity.x, target_vel.x, 8.0)
	velocity.z = move_toward(velocity.z, target_vel.z, 8.0)

# ─── Performance Distance LOD ──────────────────────────────────────────────
func _setup_visibility_notifier() -> void:
	_vis_notifier = get_node_or_null("LODVisibilityNotifier") as VisibleOnScreenNotifier3D
	if not _vis_notifier:
		for child in get_children():
			if child is VisibleOnScreenNotifier3D:
				_vis_notifier = child
				break
	if not _vis_notifier:
		_vis_notifier = VisibleOnScreenNotifier3D.new()
		_vis_notifier.name = "LODVisibilityNotifier"
		_vis_notifier.aabb = AABB(Vector3(-0.6, 0.0, -0.6), Vector3(1.2, 2.1, 1.2))
		add_child(_vis_notifier)
	if not _vis_notifier.screen_entered.is_connected(_on_lod_screen_entered):
		_vis_notifier.screen_entered.connect(_on_lod_screen_entered)
	if not _vis_notifier.screen_exited.is_connected(_on_lod_screen_exited):
		_vis_notifier.screen_exited.connect(_on_lod_screen_exited)
	_is_on_screen = _vis_notifier.is_on_screen()


func _is_visible_to_camera() -> bool:
	if _vis_notifier and is_instance_valid(_vis_notifier):
		return _vis_notifier.is_on_screen()
	return _is_on_screen


func _on_lod_screen_entered() -> void:
	_is_on_screen = true
	if _lod_tier < 2 or _is_in_combat_state() or _aim_hitbox_timer > 0.0:
		_restore_native_animation()
	_sync_combat_and_aim_features()


func _on_lod_screen_exited() -> void:
	_is_on_screen = false
	_sync_combat_and_aim_features()


func _restore_native_animation() -> void:
	_offscreen_anim_fade = 0.0
	_far_anim_accum_delta = 0.0
	if anim_tree and is_instance_valid(anim_tree):
		if anim_tree.callback_mode_process != _anim_tree_orig_callback_mode:
			anim_tree.callback_mode_process = _anim_tree_orig_callback_mode
		if not anim_tree.active:
			anim_tree.active = true


func _update_offscreen_animation_fade(delta: float) -> void:
	if not anim_tree or not is_instance_valid(anim_tree):
		return
	var in_combat := _is_in_combat_state()
	var aimed := _aim_hitbox_timer > 0.0
	if in_combat or aimed or is_defeated:
		_restore_native_animation()
		return

	var on_screen := _is_visible_to_camera()
	if on_screen:
		if _lod_tier < 2:
			_restore_native_animation()
			return
		# On-screen Tier 2 (> 55m) idle enemy: throttle AnimationTree to ~15 Hz
		var step_interval := maxi(far_onscreen_anim_tick_interval, 1)
		if step_interval <= 1:
			_restore_native_animation()
			return
		_offscreen_anim_fade = 0.0
		if anim_tree.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if not anim_tree.active:
			anim_tree.active = true
		_far_anim_accum_delta += delta
		_far_anim_tick_counter += 1
		if (_far_anim_tick_counter % step_interval) == 0:
			anim_tree.advance(_far_anim_accum_delta)
			_far_anim_accum_delta = 0.0
		return

	# Off-screen idle enemy: keep close enemies (< 28m) animated, pause Tier 1 & Tier 2
	if _lod_tier < 1:
		_restore_native_animation()
		return

	# Smoothly ramp animation speed down over lod_offscreen_anim_fade_duration when off-screen & far
	if lod_offscreen_anim_fade_duration <= 0.01:
		if anim_tree.active:
			anim_tree.active = false
		return

	if _offscreen_anim_fade < 1.0:
		_offscreen_anim_fade = minf(1.0, _offscreen_anim_fade + delta / lod_offscreen_anim_fade_duration)
		if anim_tree.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if not anim_tree.active:
			anim_tree.active = true
		var speed_scale := 1.0 - _offscreen_anim_fade
		if speed_scale > 0.02:
			anim_tree.advance(delta * speed_scale)
		if _offscreen_anim_fade >= 1.0:
			anim_tree.active = false
	elif anim_tree.active:
		anim_tree.active = false


func _setup_coarse_aim_proxy() -> void:
	if _coarse_aim_proxy and is_instance_valid(_coarse_aim_proxy):
		return
	var proxy := Area3D.new()
	proxy.name = "CoarseAimProxy"
	proxy.collision_layer = 8192 # Layer 14 (Hitboxes) so player aim & gun raycasts detect sleeping enemies
	proxy.collision_mask = 0
	proxy.monitoring = false
	proxy.monitorable = true
	proxy.set_meta("coarse_aim_proxy_owner", self)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 2.0
	col.shape = cap
	col.position = Vector3(0.0, 1.0, 0.0)
	proxy.add_child(col)
	add_child(proxy)
	_coarse_aim_proxy = proxy
	_coarse_aim_proxy_shape = col


func _is_in_combat_state() -> bool:
	if is_defeated:
		return false
	if is_targeted_for_takedown or is_takedown_defeat:
		return true
	var state_name := state_machine.get_current_state_name() if state_machine else ""
	return state_name != "" and state_name != "StateIdle" and state_name != "StateDefeated"


func request_full_hitboxes(hold_sec: float = -1.0) -> void:
	var hold := hold_sec if hold_sec > 0.0 else aim_hitbox_hold_duration
	var was_aimed := _aim_hitbox_timer > 0.0
	_aim_hitbox_timer = maxf(_aim_hitbox_timer, hold)
	if not _full_hitboxes_active or not was_aimed:
		_restore_native_animation()
		_sync_combat_and_aim_features(true)


func _set_full_hitboxes_active(active: bool, force: bool = false) -> void:
	if not force and _full_hitboxes_active == active:
		return
	_full_hitboxes_active = active
	var proxy_enabled := (not active) and visible and is_inside_tree()
	if _coarse_aim_proxy and is_instance_valid(_coarse_aim_proxy):
		_coarse_aim_proxy.collision_layer = 8192 if proxy_enabled else 0
		_coarse_aim_proxy.monitorable = proxy_enabled
	if _coarse_aim_proxy_shape and is_instance_valid(_coarse_aim_proxy_shape):
		_coarse_aim_proxy_shape.disabled = not proxy_enabled
	var sync_interval := 1 if (_is_in_combat_state() or _aim_hitbox_timer > 0.0) else _lod_phys_interval
	for hz in _hitbox_zones:
		if is_instance_valid(hz):
			if hz.has_method("set_active_for_lod"):
				hz.set_active_for_lod(active, sync_interval)
			elif hz.has_method("set_lod_sync"):
				hz.set_lod_sync(active, sync_interval)


func _sync_combat_and_aim_features(force: bool = false) -> void:
	var in_combat := _is_in_combat_state()
	var aimed := _aim_hitbox_timer > 0.0
	var state_name := state_machine.get_current_state_name() if state_machine else ""
	var moving_horiz := (velocity.x * velocity.x + velocity.z * velocity.z) > 0.01

	var want_full_hitboxes := (not enable_on_demand_hitboxes) or in_combat or aimed
	_set_full_hitboxes_active(want_full_hitboxes, force)

	if _nav_agent and is_instance_valid(_nav_agent):
		var want_avoid := (not is_defeated) and state_name == "StateHunt"
		if _nav_agent.avoidance_enabled != want_avoid:
			_nav_agent.avoidance_enabled = want_avoid
	if _lean_modifier and is_instance_valid(_lean_modifier):
		var want_lean := in_combat or (not is_defeated and _lod_tier == 0 and moving_horiz)
		if _lean_modifier.active != want_lean:
			_lean_modifier.active = want_lean
	if _head_look_modifier and is_instance_valid(_head_look_modifier):
		var want_head := (not is_defeated) and (in_combat or aimed)
		if _head_look_modifier.active != want_head:
			_head_look_modifier.active = want_head
	if _hit_reaction_modifier and is_instance_valid(_hit_reaction_modifier):
		var want_hit_react := in_combat or aimed or (_hit_reaction_active_timer > 0.0)
		if _hit_reaction_modifier.active != want_hit_react:
			_hit_reaction_modifier.active = want_hit_react
	if face_controller and is_instance_valid(face_controller):
		var want_face := (not is_defeated) and _is_visible_to_camera() and (in_combat or aimed)
		if face_controller.is_processing() != want_face:
			face_controller.set_process(want_face)
	for gh in _grab_hitboxes:
		if is_instance_valid(gh):
			if gh.is_physics_processing() != in_combat:
				gh.set_physics_process(in_combat)
			if in_combat and gh.has_method("set_lod_sync"):
				gh.set_lod_sync(_lod_phys_interval)


func register_hitbox_zone(hz: Node) -> void:
	if hz and not _hitbox_zones.has(hz):
		_hitbox_zones.append(hz)
		if hz.has_method("set_active_for_lod"):
			hz.set_active_for_lod(_full_hitboxes_active, _lod_phys_interval)
		elif hz.has_method("set_lod_sync"):
			hz.set_lod_sync(_full_hitboxes_active, _lod_phys_interval)


func _wake_from_lod() -> void:
	_restore_native_animation()
	if _lod_tier != 0:
		_apply_lod_tier(0)
	else:
		_sync_combat_and_aim_features(true)


func _update_distance_lod(delta: float) -> void:
	if not enable_distance_lod:
		if _lod_tier != 0:
			_apply_lod_tier(0)
		_restore_native_animation()
		return

	_lod_check_timer -= delta
	if _lod_check_timer > 0.0:
		return
	_lod_check_timer = 0.2

	# Always stay at full LOD during active combat, hits, knockdowns, takedowns, hunting, or when aimed at
	if _is_in_combat_state() or _aim_hitbox_timer > 0.0:
		if _lod_tier != 0:
			_apply_lod_tier(0)
		_restore_native_animation()
		return

	var ref_pos := Vector3.ZERO
	var has_ref := false
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam and is_instance_valid(cam):
		ref_pos = cam.global_position
		has_ref = true
	elif current_target and is_instance_valid(current_target):
		ref_pos = current_target.global_position
		has_ref = true
	if not has_ref:
		return

	var dist_sq := global_position.distance_squared_to(ref_pos)
	var near_sq := lod_near_distance * lod_near_distance
	var far_sq := lod_far_distance * lod_far_distance

	var desired_tier := 0
	if dist_sq > far_sq:
		desired_tier = 2
	elif dist_sq > near_sq:
		desired_tier = 1

	if desired_tier != _lod_tier:
		_apply_lod_tier(desired_tier)


func _apply_lod_tier(tier: int) -> void:
	_lod_tier = tier
	var interval := 1
	match tier:
		0:
			interval = 1
			_restore_native_animation()
		1:
			interval = maxi(lod_mid_hitbox_interval, 2)
			if _is_visible_to_camera():
				_restore_native_animation()
		2:
			interval = maxi(lod_far_hitbox_interval, 4)

	_lod_phys_interval = interval
	if interval == 1:
		_lod_phys_tick = 0
		_lod_proc_accum = 0.0
	if state_machine and state_machine.has_method("set_physics_tick_interval"):
		state_machine.set_physics_tick_interval(interval)
	_sync_combat_and_aim_features(true)


# ─── Movement & Grounding ─────────────────────────────────────────────────
## Sets X/Z velocity while preserving vertical velocity for gravity/floor snapping.
func set_horizontal_velocity(horizontal_vel: Vector3) -> void:
	velocity.x = horizontal_vel.x
	velocity.z = horizontal_vel.z


func _step_character_movement(delta: float) -> void:
	if is_defeated:
		return
	var grounded := is_on_floor()
	var moving_horiz := (velocity.x * velocity.x + velocity.z * velocity.z) > 0.0001
	if grounded and not moving_horiz:
		velocity.y = 0.0
		return
	if grounded:
		velocity.y = 0.0
	else:
		velocity.y += get_gravity().y * delta
	move_and_slide()


func _update_foot_ik_state() -> void:
	if not _foot_ik or not is_instance_valid(_foot_ik):
		return
	var moving_horiz := (velocity.x * velocity.x + velocity.z * velocity.z) > 0.01
	var ik_allowed := enable_foot_ik and not is_defeated and _lod_tier == 0 and _is_visible_to_camera() \
			and (_is_in_combat_state() or _aim_hitbox_timer > 0.0 or moving_horiz)
	if ik_allowed and state_machine and state_machine.current_state:
		var sname := state_machine.current_state.name
		if sname in ["StateKnockdown", "StateTakedownable", "StateGetUp", "StateDefeated", "StateStun", "StateHitPush"]:
			ik_allowed = false
		elif sname == "StateAttack" and state_machine.is_holding_player():
			ik_allowed = false
	if ik_allowed and foot_ik_max_distance > 0.0:
		var vp := get_viewport()
		var cam := vp.get_camera_3d() if vp else null
		if cam and is_instance_valid(cam):
			if global_position.distance_squared_to(cam.global_position) > foot_ik_max_distance * foot_ik_max_distance:
				ik_allowed = false
	_foot_ik.set_ik_enabled(ik_allowed)


# ─── Procedural Animation ──────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	var timers_expired := false
	if _aim_hitbox_timer > 0.0:
		_aim_hitbox_timer = maxf(0.0, _aim_hitbox_timer - delta)
		if _aim_hitbox_timer == 0.0:
			timers_expired = true
	if _hit_reaction_active_timer > 0.0:
		_hit_reaction_active_timer = maxf(0.0, _hit_reaction_active_timer - delta)
		if _hit_reaction_active_timer == 0.0:
			timers_expired = true
	if timers_expired:
		_sync_combat_and_aim_features()

	_step_character_movement(delta)
	_update_distance_lod(delta)
	_update_offscreen_animation_fade(delta)
	_update_foot_ik_state()

	if is_takedown_defeat and not is_defeated:
		_takedown_defeat_failsafe_timer += delta
		if _takedown_defeat_failsafe_timer >= 3.0:
			_takedown_defeat_failsafe_timer = 0.0
			_trigger_defeat()

	target_update_timer -= delta
	if target_update_timer <= 0.0:
		if _lod_tier == 2:
			target_update_timer = randf_range(3.5, 5.0)
		elif _lod_tier == 1:
			target_update_timer = randf_range(2.0, 3.5)
		else:
			target_update_timer = randf_range(1.0, 2.0)
		_update_target()

	var proc_delta := delta
	if _lod_phys_interval > 1:
		_lod_proc_accum += delta
		_lod_phys_tick += 1
		if (_lod_phys_tick % _lod_phys_interval) != 0:
			return
		proc_delta = _lod_proc_accum
		_lod_proc_accum = 0.0

	_update_act3_mesh_juice(proc_delta)
	_update_aura_overlays(proc_delta)
	_update_attack_prep_vfx()
	_update_skeleton_tilt(proc_delta)

	# Process footstep sound logic based on animation play position and loaded markers
	var horiz_vel_sq := velocity.x * velocity.x + velocity.z * velocity.z
	if not is_defeated and _lod_tier < 2 and (horiz_vel_sq > 0.05 or _last_norm_pos >= 0.0):
		if anim_tree and anim_tree.active:
			if not _anim_playback:
				_anim_playback = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
			var pb = _anim_playback
			if pb:
				var current_node = pb.get_current_node()
				if current_node == anim_set.walk_anim or current_node == anim_set.dead_walk:
					var is_moving = horiz_vel_sq > 0.05
					if is_moving:
						var length = 1.0 # Walk and DeadWalk animations are 1.0s cycles
						var play_pos = pb.get_current_play_position()
						var norm_pos = fmod(play_pos / length, 1.0)
						
						var active_markers = _dead_walk_markers if current_node == anim_set.dead_walk else _walk_markers
						
						# Check crossings for each marker
						if _last_norm_pos >= 0.0:
							for marker_ratio in active_markers:
								if _last_norm_pos > norm_pos: # Wrap around!
									if _last_norm_pos < marker_ratio or norm_pos >= marker_ratio:
										var now = Time.get_ticks_msec()
										if now - _last_step_time > 220:
											_last_step_time = now
											SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)
										break
								else:
									if _last_norm_pos < marker_ratio and norm_pos >= marker_ratio:
										var now = Time.get_ticks_msec()
										if now - _last_step_time > 220:
											_last_step_time = now
											SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)
										break
						_last_norm_pos = norm_pos
					else:
						if _last_norm_pos >= 0.0:
							var now = Time.get_ticks_msec()
							if now - _last_step_time > 220:
								_last_step_time = now
								SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)
						_last_norm_pos = -1.0
				else:
					if _last_norm_pos >= 0.0:
						var now = Time.get_ticks_msec()
						if now - _last_step_time > 220:
							_last_step_time = now
							SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)
					_last_norm_pos = -1.0
			else:
				_last_norm_pos = -1.0
		else:
			_last_norm_pos = -1.0
	else:
		_last_norm_pos = -1.0


func _update_skeleton_tilt(delta: float) -> void:
	if not rig: return
	# Enforce clean X and Z rotations on the root body
	rotation.x = 0.0
	rotation.z = 0.0
	
	var current_y_rot = atan2(global_transform.basis.z.x, global_transform.basis.z.z)
	var rotation_delta = angle_difference(last_y_rotation, current_y_rot)
	last_y_rotation = current_y_rot
	
	# Determine if we should suppress tilt during rapid/instant rotations
	var suppress_tilt = false
	if state_machine and state_machine.current_state:
		var state_name = state_machine.current_state.name
		if state_name in ["StateTurnBack", "StateKnockdown"]:
			suppress_tilt = true
			
	# Also suppress on huge single-frame rotation snaps (e.g. grab alignment)
	if abs(rotation_delta) > deg_to_rad(15.0):
		suppress_tilt = true
		
	if suppress_tilt:
		# Smoothly relax existing tilt back to zero
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, delta * tilt_speed)
		# Reset tracking variables to prevent spikes upon exiting suppression
		_smoothed_turn_speed = 0.0
		_smoothed_angular_velocity = 0.0
		return
		
	var angular_velocity = 0.0
	if delta > 0.0:
		angular_velocity = rotation_delta / delta
		
	# Clamp angular velocity to reasonable maximum to prevent single-frame spikes
	angular_velocity = clampf(angular_velocity, -PI * 2.0, PI * 2.0)
	
	var raw_speed = abs(angular_velocity)
	if raw_speed > _smoothed_turn_speed:
		_smoothed_turn_speed = lerp(_smoothed_turn_speed, raw_speed, delta * 25.0)
	else:
		_smoothed_turn_speed = lerp(_smoothed_turn_speed, raw_speed, delta * 18.0)
		
	_smoothed_angular_velocity = lerp(_smoothed_angular_velocity, angular_velocity, delta * 15.0)
	
	var turn_tilt_deg = -_smoothed_angular_velocity * rotation_tilt_sensitivity
	var turn_tilt_rad = deg_to_rad(turn_tilt_deg)
	
	var target_z = clamp(turn_tilt_rad, deg_to_rad(-max_roll_angle), deg_to_rad(max_roll_angle))
	
	rig.rotation.z = lerp_angle(rig.rotation.z, target_z, delta * tilt_speed)

func _find_skeleton(node: Node) -> Skeleton3D:
	var candidates: Array[Skeleton3D] = []
	_collect_skeletons(node, candidates)
	var fallback: Skeleton3D = candidates[0] if not candidates.is_empty() else null

	# Prefer a visible, skinned rig with DEF-foot.L (skips empty metarig and hidden rigs like GunZom's ZombieModel).
	for skel in candidates:
		var hidden_in_rig := false
		var cur: Node = skel
		while cur and cur != node:
			if cur is Node3D and not (cur as Node3D).visible:
				hidden_in_rig = true
				break
			cur = cur.get_parent()
		if hidden_in_rig:
			continue
		var has_visible_mesh := false
		for child in skel.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).visible:
				has_visible_mesh = true
				break
		if has_visible_mesh and skel.find_bone("DEF-foot.L") != -1:
			return skel

	for skel in candidates:
		if skel.find_bone("DEF-foot.L") != -1:
			return skel
	return fallback


func _collect_skeletons(node: Node, out: Array[Skeleton3D]) -> void:
	if node is Skeleton3D:
		out.append(node as Skeleton3D)
	for child in node.get_children():
		_collect_skeletons(child, out)

func trigger_impact_sway(is_takedown: bool) -> void:
	var skeleton = _find_skeleton(self)
	if skeleton:
		var lean = skeleton.get_node_or_null("EnemyLeanModifier")
		if lean and lean.has_method("trigger_impact_sway"):
			lean.trigger_impact_sway(is_takedown)

func get_current_target() -> Node3D:
	if current_target == null:
		_update_target()
	return current_target

func _update_target() -> void:
	var player = EnemyRegistry.get_player()
	if player == null or player.HP <= 0:
		current_target = null
		return
	current_target = player

func _exit_tree() -> void:
	EnemyRegistry.unregister_enemy(self)
	_check_stop_combat_music()

func _check_stop_combat_music() -> void:
	if not EnemyRegistry.is_any_in_combat():
		if SoundManager:
			SoundManager.play_music_non_combat()
		if show_debug_label:
			print("No enemies left in combat. Transitioning to non-combat music.")

func reset_for_spawn() -> void:
	_life_id += 1
	MAX_HP = float(randi_range(8, 11))
	current_hp = MAX_HP
	is_defeated = false
	is_takedown_defeat = false
	_takedown_defeat_failsafe_timer = 0.0
	_kill_registered = false
	_second_chance_used = false
	last_hit_zone = "body"
	attack_blocked = false
	last_attack_time = -100.0
	_last_rear_warning_time = -100.0
	_last_voice_gethit_time = -100.0
	_last_takedown_hit_time = -100.0
	next_idle_offset = -1.0
	has_ever_hunted = false
	_current_idle_variant = ""
	_assigned_dance = ""
	_idle_variant_request_id += 1
	guaranteed_grab_next_attack = false
	selected_attack_type = ""
	last_normal_attack = ""
	current_target = null
	target_update_timer = 0.0
	last_y_rotation = 0.0
	_smoothed_turn_speed = 0.0
	_smoothed_angular_velocity = 0.0
	_takedown_aura_alpha = 0.0
	_left_hand_aura_alpha = 0.0
	_right_hand_aura_alpha = 0.0
	current_attack_type = ""
	last_hit_entered_act1 = false
	last_hit_was_lethal = false
	_last_norm_pos = -1.0
	_last_step_time = 0
	
	const PITCH_INCREMENTS = [1.0, 1.05, 1.10, 1.15]
	custom_pitch_scale = PITCH_INCREMENTS.pick_random()

	# Kill any model juice shake
	if _model_juice_tween and _model_juice_tween.is_valid():
		_model_juice_tween.kill()
	var model = get_node_or_null("ZombieModel")
	if model and _has_stored_model_baseline:
		model.position = _model_original_pos
		model.scale = _model_original_scale

	# Reset meshes transparency and overlays
	for mesh in _enemy_meshes:
		if is_instance_valid(mesh):
			mesh.transparency = 0.0
			mesh.material_overlay = null

	# Reset attack prep particles
	_set_particle_tree_emitting(_prep_particle_left, false)
	_set_particle_tree_emitting(_prep_particle_right, false)

	# Reset collision
	collision_layer = 0
	set_collision_layer_value(3, true)
	set_collision_mask_value(3, true)
	set_collision_mask_value(2, true)
	set_collision_mask_value(5, true)
	set_collision_mask_value(1, true)
	velocity = Vector3.ZERO

	# Reset nav agent
	var nav = get_node_or_null("NavigationAgent3D") as NavigationAgent3D
	if nav:
		nav.avoidance_enabled = false
		nav.set_velocity(Vector3.ZERO)

	_aim_hitbox_timer = 0.0
	_hit_reaction_active_timer = 0.0
	_aura_overlays_active = false

	if _foot_ik and is_instance_valid(_foot_ik):
		_foot_ik.reset()

	# Reset bone modifiers
	var skel = _find_skeleton(self)
	if skel:
		for child in skel.get_children():
			if child.has_method("reset"):
				child.reset()

	# Reset face controller
	if face_controller and face_controller.has_method("reset"):
		face_controller.reset()

	# Reset AnimationTree runtime conditions (never touches .tres)
	if anim_tree:
		anim_tree.set("parameters/conditions/defeated", false)
		reset_getup_conditions()
		if has_idle_transition_node():
			_current_idle_variant = COMBAT_IDLE
			anim_tree.set(PARAM_IDLE_TRANSITION_REQ, COMBAT_IDLE)

	# Reset state machine to StateIdle
	if state_machine:
		state_machine.initialize("StateIdle")

	_wake_from_lod()
	_disable_attack_hitboxes()
	_sync_combat_and_aim_features(true)
	EnemyRegistry.register_enemy(self)

func deactivate_for_pool() -> void:
	_aim_hitbox_timer = 0.0
	_hit_reaction_active_timer = 0.0
	_apply_lod_tier(2)
	_set_full_hitboxes_active(false, true)
	if _coarse_aim_proxy and is_instance_valid(_coarse_aim_proxy):
		_coarse_aim_proxy.collision_layer = 0
		_coarse_aim_proxy.monitorable = false
	if _coarse_aim_proxy_shape and is_instance_valid(_coarse_aim_proxy_shape):
		_coarse_aim_proxy_shape.disabled = true
	if _foot_ik and is_instance_valid(_foot_ik):
		_foot_ik.reset()
	EnemyRegistry.unregister_enemy(self)
	# Release any attack token held
	var token_mgr = get_node_or_null("/root/AttackTokenManager")
	if token_mgr and token_mgr.has_method("release_token"):
		token_mgr.release_token(self)
	_set_particle_tree_emitting(_prep_particle_left, false)
	_set_particle_tree_emitting(_prep_particle_right, false)
	if _model_juice_tween and _model_juice_tween.is_valid():
		_model_juice_tween.kill()


func step_1() -> void:
	if not is_defeated:
		SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)


func step_2() -> void:
	if not is_defeated:
		SoundManager.play_3d("zombie_footstep", self, 0.0, -1.0, custom_pitch_scale)

func get_head_position() -> Vector3:
	return _get_zone_bone_position("head")

func _get_zone_bone_position(zone: String) -> Vector3:
	var skeleton = _find_skeleton(self)
	if not skeleton:
		return global_position
		
	var target_bone = ""
	match zone:
		"head":
			target_bone = "DEF-spine.006"
		"left_foot":
			target_bone = "DEF-foot.L"
		"right_foot":
			target_bone = "DEF-foot.R"
		"left_leg":
			target_bone = "DEF-shin.L.001"
		"right_leg":
			target_bone = "DEF-shin.R.001"
		"left_arm":
			target_bone = "DEF-hand.L"
		"right_arm":
			target_bone = "DEF-hand.R"
		"body":
			target_bone = "DEF-spine.003"
		_:
			target_bone = "DEF-spine.003"
			
	var bone_idx = skeleton.find_bone(target_bone)
	# Alternate bone fallbacks if specific bones don't exist in the skeleton
	if bone_idx == -1:
		if "left_leg" in zone:
			bone_idx = skeleton.find_bone("DEF-thigh.L.001")
		elif "right_leg" in zone:
			bone_idx = skeleton.find_bone("DEF-thigh.R.001")
		elif "left_arm" in zone:
			bone_idx = skeleton.find_bone("DEF-forearm.L.001")
		elif "right_arm" in zone:
			bone_idx = skeleton.find_bone("DEF-forearm.R.001")
		elif "body" in zone or target_bone == "DEF-spine.003":
			bone_idx = skeleton.find_bone("DEF-spine.001")
			if bone_idx == -1:
				bone_idx = skeleton.find_bone("DEF-spine")
			if bone_idx == -1:
				bone_idx = skeleton.find_bone("Hips")
				
	if bone_idx != -1:
		return skeleton.global_transform * skeleton.get_bone_global_pose(bone_idx).origin
	return global_position


# ─── Act 3 Visual Mesh Juice Helpers ──────────────────────────────────────────
func _get_visual_model_node() -> Node3D:
	for path in ["ZombieModel", "Re4Lom Base Rig", "All zombie fix", "rig"]:
		var node = get_node_or_null(path)
		if node and node is Node3D:
			return node
	var skel = _find_skeleton(self)
	if skel and skel.get_parent() is Node3D and skel.get_parent() != self:
		return skel.get_parent() as Node3D
	elif skel:
		return skel
	return self


func trigger_act2_anticipation_juice(hit_direction: Vector3, duration: float, mesh_pop_scale: float = 1.30, stretch_factor: float = 1.35, shake_amp: float = 0.06, shake_freq: float = 30.0) -> void:
	var model_node = _get_visual_model_node()
	if not is_instance_valid(model_node):
		return
		
	if not _has_stored_model_baseline:
		_model_original_pos = model_node.position
		_model_original_scale = model_node.scale
		_has_stored_model_baseline = true

	if _model_juice_tween and _model_juice_tween.is_running():
		_model_juice_tween.kill()

	# Combine Frame-1 Mesh Pop (mesh_pop_scale) + Directional Squash & Stretch (stretch_factor)
	var stretch_y = 1.0 / sqrt(clamp(stretch_factor, 1.0, 2.0))
	var stretch_xz = clamp(stretch_factor, 1.0, 2.0)
	var pop = clamp(mesh_pop_scale, 1.0, 2.0)

	var target_scale = Vector3(
		_model_original_scale.x * stretch_xz * pop,
		_model_original_scale.y * stretch_y * pop,
		_model_original_scale.z * stretch_xz * pop
	)

	model_node.scale = target_scale

	_model_juice_shake_timer = duration
	_model_juice_shake_duration = max(duration, 0.01)
	_model_juice_shake_amp = shake_amp
	_model_juice_shake_freq = shake_freq

	# Create elastic rebound back to baseline scale as transition to Act 3 launch occurs
	_model_juice_tween = create_tween()
	_model_juice_tween.set_trans(Tween.TRANS_ELASTIC)
	_model_juice_tween.set_ease(Tween.EASE_OUT)
	_model_juice_tween.tween_property(model_node, "scale", _model_original_scale, max(duration * 1.8, 0.35)).set_delay(duration * 0.7)


func trigger_act3_mesh_juice(hit_direction: Vector3, windup_duration: float, stretch_factor: float = 1.35, shake_amp: float = 0.06, shake_freq: float = 24.0) -> void:
	trigger_act2_anticipation_juice(hit_direction, windup_duration, 1.15, stretch_factor, shake_amp, shake_freq)


func _update_act3_mesh_juice(delta: float) -> void:
	if _model_juice_shake_timer > 0.0:
		_model_juice_shake_timer -= delta
		var model_node = _get_visual_model_node()
		if is_instance_valid(model_node):
			if _model_juice_shake_timer > 0.0:
				var decay = _model_juice_shake_timer / _model_juice_shake_duration
				var offset_x = sin(_model_juice_shake_timer * _model_juice_shake_freq * TAU) * _model_juice_shake_amp * decay
				var offset_z = cos(_model_juice_shake_timer * _model_juice_shake_freq * TAU * 1.25) * _model_juice_shake_amp * decay
				model_node.position = _model_original_pos + Vector3(offset_x, 0.0, offset_z)
			else:
				model_node.position = _model_original_pos


func is_behind_player_view(front_arc_deg: float = 140.0) -> bool:
	if not is_inside_tree():
		return false
	var target: Node3D = get_current_target()
	if not is_instance_valid(target) or not target.is_in_group("player"):
		return false
	var view_forward: Vector3 = Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam and is_instance_valid(cam):
		view_forward = -cam.global_transform.basis.z
	else:
		view_forward = -target.global_transform.basis.z
	view_forward.y = 0.0
	if view_forward.length_squared() < 0.0001:
		return false
	view_forward = view_forward.normalized()
	var to_enemy: Vector3 = global_position - target.global_position
	to_enemy.y = 0.0
	if to_enemy.length_squared() < 0.0001:
		return false
	var cos_half_arc: float = cos(deg_to_rad(clampf(front_arc_deg, 0.0, 360.0) * 0.5))
	return view_forward.dot(to_enemy.normalized()) < cos_half_arc


func trigger_rear_audio_warning(cooldown: float = 2.5) -> bool:
	var time_now: float = Time.get_ticks_msec() / 1000.0
	if time_now - _last_rear_warning_time < cooldown:
		return false
	_last_rear_warning_time = time_now
	var event: String = "vo_zombie_m_melee_geeting" if voice_character == "Zombie Male" else "vo_zombie_f_melee_greeting"
	SoundManager.play_3d(event, self, 0.0, -1.0, custom_pitch_scale, false, true)
	if is_inside_tree():
		var followers: Array = get_tree().get_nodes_in_group("Anchalee")
		if not followers.is_empty():
			var follower = followers[0]
			if is_instance_valid(follower) and follower.has_method("try_warn_player_rear_threat"):
				follower.try_warn_player_rear_threat(self)
	return true


func play_takedown_launch_voiceline(allow_defeated: bool = false) -> void:
	if not is_defeated or allow_defeated:
		var event_name = "vo_zombie_m_melee_gethit" if voice_character == "Zombie Male" else "vo_zombie_f_melee_gethit"
		SoundManager.play_3d(event_name, self, 0.0, -1.0, custom_pitch_scale)
