@tool
## PlayerStatHUD — Visual HUD for player stats.
## Renders: player HP ring with 3D portrait, water/air bars,
## follower HP ring with 3D portrait, kill count, and timer.
## Designed to be fully tinker-ready with real nodes in the Godot Editor.
class_name PlayerStatHUD
extends CanvasLayer

# ═══════════════════════════════════════════════════════════════════════════
#                         COMPONENT NODE REFERENCES
#  Can be wired in the Inspector or automatically resolved by scene hierarchy.
# ═══════════════════════════════════════════════════════════════════════════

@export_group("Component Nodes")
@export var hud_root: Control
@export var bottom_right_cluster: Control
@export var water_bar: HudResourceBar
@export var air_bar: HudResourceBar
@export var debuff_label: Label

@export_group("Player Portrait")
@export var player_portrait: HudHPRing
@export var player_svc: SubViewportContainer
@export var player_viewport: SubViewport
@export var player_camera: Camera3D

@export_group("Follower Portrait")
@export var follower_portrait: HudHPRing
@export var follower_svc: SubViewportContainer
@export var follower_viewport: SubViewport
@export var follower_camera: Camera3D

@export_group("Counters")
@export var kill_rect: TextureRect
@export var kill_label: Label
@export var time_rect: TextureRect
@export var time_label: Label

@export_group("QTE & Prompts")
@export var grab_qte: GrabQteHud
@export var reload_qte: ReloadQteHud
@export var takedown_prompt_label: Label
@export var interaction_point_hud: InteractionPointHUD
@export var pause_menu: PauseMenu

@export_group("Editor Previews")
@export var preview_reload_qte: bool = false:
	set(v):
		preview_reload_qte = v
		if not is_inside_tree() or not is_node_ready():
			return
		if not reload_qte:
			_bind_or_build_nodes()
		if reload_qte:
			reload_qte.visible = v
			if v and reload_qte.has_method("_setup_editor_preview"):
				reload_qte._setup_editor_preview()
@export var preview_grab_qte: bool = false:
	set(v):
		preview_grab_qte = v
		if not is_inside_tree() or not is_node_ready():
			return
		if not grab_qte:
			_bind_or_build_nodes()
		if grab_qte:
			grab_qte.visible = v
			if v and grab_qte.has_method("_setup_editor_preview"):
				grab_qte._setup_editor_preview()
@export var preview_takedown_prompt: bool = false:
	set(v):
		preview_takedown_prompt = v
		if not is_inside_tree() or not is_node_ready():
			return
		if not takedown_prompt_label:
			_bind_or_build_nodes()
		if takedown_prompt_label:
			takedown_prompt_label.visible = v
@export var preview_interaction_points: bool = false:
	set(v):
		preview_interaction_points = v
		if not is_inside_tree() or not is_node_ready():
			return
		if not interaction_point_hud:
			_bind_or_build_nodes()
		if interaction_point_hud:
			interaction_point_hud.visible = v
			interaction_point_hud.editor_preview_enabled = v
@export var preview_pause_menu: bool = false:
	set(v):
		preview_pause_menu = v
		if not is_inside_tree() or not is_node_ready():
			return
		if not pause_menu:
			pause_menu = get_node_or_null("PauseMenu") as PauseMenu
		if pause_menu:
			pause_menu.visible = v

# ═══════════════════════════════════════════════════════════════════════════
#                         CAMERA SETTINGS
# ═══════════════════════════════════════════════════════════════════════════

@export_group("Player Portrait 3D View")
@export var player_cam_pos := Vector3(0.0, 1.56, -0.65):
	set(v):
		player_cam_pos = v
		_on_camera_setting_changed()

@export var player_cam_look := Vector3(0.0, 1.565, 0.0):
	set(v):
		player_cam_look = v
		_on_camera_setting_changed()

@export var player_cam_size := 0.415:
	set(v):
		player_cam_size = v
		_on_camera_setting_changed()

@export_group("Follower Portrait 3D View")
@export var follower_cam_pos := Vector3(0.005, 1.385, -0.65):
	set(v):
		follower_cam_pos = v
		_on_camera_setting_changed()

@export var follower_cam_look := Vector3(0.0, 1.45, 0.0):
	set(v):
		follower_cam_look = v
		_on_camera_setting_changed()

@export var follower_cam_size := 0.415:
	set(v):
		follower_cam_size = v
		_on_camera_setting_changed()

@export_group("Portrait Face Centering & Head Tracking")
@export var camera_track_head: bool = false:
	set(v):
		camera_track_head = v
		_on_camera_setting_changed()

@export var player_face_offset: Vector3 = Vector3(0.0, 0.11, 0.0):
	set(v):
		player_face_offset = v
		_on_camera_setting_changed()

@export var player_walk_camera_track: bool = true:
	set(v):
		player_walk_camera_track = v
		_on_camera_setting_changed()

@export var player_walk_face_offset: Vector3 = Vector3.ZERO:
	set(v):
		player_walk_face_offset = v
		_on_camera_setting_changed()

@export var player_walk_lerp_in_time: float = 0.35:
	set(v):
		player_walk_lerp_in_time = maxf(0.01, v)

@export var player_walk_lerp_out_time: float = 0.45:
	set(v):
		player_walk_lerp_out_time = maxf(0.01, v)

@export var follower_face_offset: Vector3 = Vector3(0.0, 0.04, 0.0):
	set(v):
		follower_face_offset = v
		_on_camera_setting_changed()

@export var follower_duck_camera_track: bool = true:
	set(v):
		follower_duck_camera_track = v
		_on_camera_setting_changed()

@export var follower_duck_face_offset: Vector3 = Vector3.ZERO:
	set(v):
		follower_duck_face_offset = v
		_on_camera_setting_changed()

@export var follower_duck_lerp_in_time: float = 0.8:
	set(v):
		follower_duck_lerp_in_time = maxf(0.01, v)

@export var follower_duck_lerp_out_time: float = 0.7:
	set(v):
		follower_duck_lerp_out_time = maxf(0.01, v)

@export var follower_walk_camera_track: bool = true:
	set(v):
		follower_walk_camera_track = v
		_on_camera_setting_changed()

@export var follower_walk_face_offset: Vector3 = Vector3.ZERO:
	set(v):
		follower_walk_face_offset = v
		_on_camera_setting_changed()

@export var follower_walk_lerp_in_time: float = 0.35:
	set(v):
		follower_walk_lerp_in_time = maxf(0.01, v)

@export var follower_walk_lerp_out_time: float = 0.45:
	set(v):
		follower_walk_lerp_out_time = maxf(0.01, v)

@export var cam_distance: float = 0.65:
	set(v):
		cam_distance = v
		_on_camera_setting_changed()

@export_range(0.0, 1.0, 0.05) var action_head_look_influence: float = 0.5:
	set(v):
		action_head_look_influence = v

@export var head_look_lerp_speed: float = 6.0:
	set(v):
		head_look_lerp_speed = v

@export_range(0.0, 1.0, 0.05) var follower_action_head_look_influence: float = 0.5:
	set(v):
		follower_action_head_look_influence = v

@export var follower_head_look_lerp_speed: float = 6.0:
	set(v):
		follower_head_look_lerp_speed = v

@export_group("Player Portrait Lean & Tilt")
@export var player_portrait_lean_enabled: bool = true
@export var player_portrait_lean_multiplier: float = 1.0
@export var player_portrait_side_tilt_multiplier: float = 0.5
@export var player_portrait_reverse_side_tilt: bool = false
@export var player_portrait_tilt_speed: float = 12.0

@export_group("Portrait Performance")
@export var enable_portrait_throttling: bool = false
@export_range(5.0, 60.0, 1.0) var portrait_update_fps: float = 20.0
@export var disable_portrait_msaa: bool = true

var _p_portrait_accum: float = 0.0
var _f_portrait_accum: float = 0.0
var _p_portrait_force_update: bool = true
var _f_portrait_force_update: bool = true
var _portrait_stagger_init: bool = false
var _portrait_perf_configured: bool = false

@export_group("Portrait Animation")
@export var player_idle_speed_scale: float = 0.7
@export var player_walk_idle_speed_scale: float = 1.1
@export var player_sprint_idle_speed_scale: float = 1.6
@export var follower_idle_speed_scale: float = 1.0

# ═══════════════════════════════════════════════════════════════════════════
#                           COLOUR PALETTE
# ═══════════════════════════════════════════════════════════════════════════

@export_group("Air Gauge Colors")
## Rest/normal color of the air gauge fill.
@export var air_normal_color: Color = Color("b2ebf2"):
	set(v):
		air_normal_color = Color("b2ebf2") if v == null else v
		_default_air_color = air_normal_color
## Color when SuperPump is ready to charge.
@export var air_super_ready_color: Color = Color(1.0, 0.9, 0.1):
	set(v):
		air_super_ready_color = Color(1.0, 0.9, 0.1) if v == null else v
## Color when SuperPump is fully charged or actively running.
@export var air_super_active_color: Color = Color(1.0, 0.2, 0.2):
	set(v):
		air_super_active_color = Color(1.0, 0.2, 0.2) if v == null else v

const C_AIR_NORMAL := Color("b2ebf2")
const C_AIR_SUPER_READY := Color(1.0, 0.9, 0.1)
const C_AIR_SUPER_ACTIVE := Color(1.0, 0.2, 0.2)


# ═══════════════════════════════════════════════════════════════════════════
#                        INTERNAL STATE
# ═══════════════════════════════════════════════════════════════════════════

var _player: Node = null
var _follower: Node = null
var _gun_controller: Node = null
var _main_player_fc: Node = null       # PlayerFaceController on the real model
var _main_follower_fc: Node = null     # AnchaleeFaceController on the real model

var _player_portrait_setup: bool = false
var _follower_portrait_setup: bool = false

# Unique portrait material references for face syncing
var _p_eye_mat: StandardMaterial3D = null
var _p_mouth_mat: StandardMaterial3D = null
var _p_eye_idx: int = 2
var _p_mouth_idx: int = 3

var _f_eye_mat: StandardMaterial3D = null
var _f_mouth_mat: StandardMaterial3D = null
var _f_eye_idx: int = 0
var _f_mouth_idx: int = 1

# Player head rotation mimic & camera tracking references
var _p_src_skel: Skeleton3D = null
var _p_dst_skel: Skeleton3D = null
var _p_head_idx: int = -1
var _p_anim_player: AnimationPlayer = null
var _p_head_rest_rot: Quaternion = Quaternion.IDENTITY
var _p_current_head_rot: Quaternion = Quaternion.IDENTITY
var _current_head_look_influence: float = 1.0
var _p_current_tilt_x: float = 0.0
var _p_current_tilt_z: float = 0.0
var _p_lean_modifier: Node = null
var _current_player_idle_speed: float = 0.7
var _p_cam_curr_pos: Vector3 = Vector3(0.005, 1.56, -0.65)
var _p_cam_curr_look: Vector3 = Vector3(0.0, 1.56, 0.0)
var _p_current_walk_offset: Vector3 = Vector3.ZERO
var _p_cam_initialized: bool = false
var _p_last_active_state: String = "idle"

# Follower head rotation mimic & camera tracking references
var _f_src_skel: Skeleton3D = null
var _f_dst_skel: Skeleton3D = null
var _f_head_idx: int = -1
var _f_head_rest_rot: Quaternion = Quaternion.IDENTITY
var _f_current_head_rot: Quaternion = Quaternion.IDENTITY
var _f_current_head_look_influence: float = 1.0
var _f_anim_player: AnimationPlayer = null
var _f_anim_tree: AnimationTree = null
var _f_cam_curr_pos: Vector3 = Vector3(0.005, 1.385, -0.65)
var _f_cam_curr_look: Vector3 = Vector3(0.0, 1.45, 0.0)
var _f_current_action_offset: Vector3 = Vector3.ZERO
var _f_cam_initialized: bool = false
var _f_last_active_state: String = "idle"

var _last_debuff_text: String = ""
var _default_air_color: Color = Color("b2ebf2")
var _font_sub: Font = null
var _font_body: Font = null
var _mask_shader: Shader = null

# Combat reaction state tracking
var _last_water_val: float = -1.0
var _last_air_val: float = -1.0
var _last_player_hp: float = -1.0
var _last_follower_hp: float = -1.0
var _last_player_hit_state: bool = false
var _last_follower_hit_state: bool = false
var _last_player_grab_state: bool = false

# 3D Portrait camera impact shake
var _p_cam_impact_trauma: float = 0.0
var _p_cam_impact_offset: Vector3 = Vector3.ZERO
var _f_cam_impact_trauma: float = 0.0
var _f_cam_impact_offset: Vector3 = Vector3.ZERO

# ═══════════════════════════════════════════════════════════════════════════
#                            LIFECYCLE
# ═══════════════════════════════════════════════════════════════════════════

func _ready() -> void:
	_bind_or_build_nodes()

	if Engine.is_editor_hint():
		_setup_editor_portraits()
		return

	add_to_group("player_ui")

	_font_sub  = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")
	_font_body = preload("res://scenes/font/iannnnnVCD 2007 Bold.ttf")
	_mask_shader = preload("res://shaders/circle_mask.gdshader")

	# Hide legacy child labels from old UI.gd (e.g. $HP, $Water, $Air if in player.tscn)
	for child in get_children():
		if child is Control and child != hud_root:
			var cname := child.name.to_lower()
			if cname in ["hp", "water", "air", "shockwavedrawer"]:
				child.visible = false

	_find_references()
	_try_setup_portraits()

	if reload_qte:
		reload_qte.visible = preview_reload_qte if Engine.is_editor_hint() else false
		if Engine.is_editor_hint() and preview_reload_qte and reload_qte.has_method("_setup_editor_preview"):
			reload_qte._setup_editor_preview()
	if grab_qte:
		grab_qte.visible = preview_grab_qte if Engine.is_editor_hint() else false
		if Engine.is_editor_hint() and preview_grab_qte and grab_qte.has_method("_setup_editor_preview"):
			grab_qte._setup_editor_preview()
	if takedown_prompt_label:
		takedown_prompt_label.visible = preview_takedown_prompt if Engine.is_editor_hint() else false

	if not Engine.is_editor_hint() and (not interaction_point_hud or not is_instance_valid(interaction_point_hud)):
		# Try loading the customized InteractionPointHUD node from player_stat_hud.tscn first
		var hud_scene := load("res://scenes/player/player_stat_hud.tscn") as PackedScene
		if hud_scene:
			var temp_inst := hud_scene.instantiate()
			var custom_pin := temp_inst.get_node_or_null("HUDRoot/InteractionPointHUD") as InteractionPointHUD
			if custom_pin:
				custom_pin.owner = null
				custom_pin.get_parent().remove_child(custom_pin)
				interaction_point_hud = custom_pin
			temp_inst.queue_free()

		if not interaction_point_hud or not is_instance_valid(interaction_point_hud):
			var hud_script = preload("res://scripts/ui/interaction_point_hud.gd")
			interaction_point_hud = hud_script.new()
			interaction_point_hud.name = "InteractionPointHUD"

		if hud_root:
			hud_root.add_child(interaction_point_hud)
		else:
			add_child(interaction_point_hud)

	if interaction_point_hud:
		if Engine.is_editor_hint():
			interaction_point_hud.visible = preview_interaction_points
			interaction_point_hud.editor_preview_enabled = preview_interaction_points
		else:
			interaction_point_hud.editor_preview_enabled = false
			interaction_point_hud.visible = true

	if not Engine.is_editor_hint():
		_setup_pause_menu()


func _setup_pause_menu() -> void:
	if pause_menu and is_instance_valid(pause_menu):
		return
	var existing_child := get_node_or_null("PauseMenu") as PauseMenu
	if existing_child:
		pause_menu = existing_child
		return
	var tree := get_tree()
	if tree:
		var existing_group := tree.get_first_node_in_group("pause_menu") as PauseMenu
		if existing_group and is_instance_valid(existing_group):
			pause_menu = existing_group
			return
	var pause_scene := load("res://scenes/ui/pause_menu.tscn") as PackedScene
	if pause_scene:
		pause_menu = pause_scene.instantiate() as PauseMenu
	if not pause_menu:
		pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		if player_viewport == null:
			_bind_or_build_nodes()
		if player_viewport and not player_viewport.has_node("EditorPreviewHead"):
			_setup_editor_portraits()
		_ensure_editor_preview_skeletons()
		_sync_editor_cameras()
		return

	_refresh_references()
	_try_setup_portraits()

	# ── Visibility ──
	var should_show := true
	var gm: Node = get_tree().root.get_node_or_null("GameManager") if (get_tree() and get_tree().root) else null
	if gm:
		var show_stat: bool = bool(gm.get("show_player_stat_ui")) if "show_player_stat_ui" in gm else true
		var show_gp: bool = bool(gm.get("show_gameplay_ui")) if "show_gameplay_ui" in gm else true
		should_show = show_stat and show_gp
	if _player and "HP" in _player and _player.HP <= 0:
		should_show = false

	if hud_root:
		hud_root.visible = should_show
	if not should_show:
		if player_viewport:
			player_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if follower_viewport:
			follower_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return

	_ensure_portrait_viewport_perf()
	_update_player_hp()
	_update_bars()
	_update_follower()
	_update_debuff()
	_update_counters()
	_sync_faces()
	_tick_portrait_viewports(delta)

# ═══════════════════════════════════════════════════════════════════════════
#                    NODE BINDING & FALLBACK CREATION
# ═══════════════════════════════════════════════════════════════════════════

var _is_binding_nodes: bool = false

func _bind_or_build_nodes() -> void:
	if _is_binding_nodes:
		return
	_is_binding_nodes = true
	_do_bind_or_build_nodes()
	_is_binding_nodes = false

func _do_bind_or_build_nodes() -> void:
	# 0. Hide any editor preview background (e.g. $bg)
	for child in get_children():
		if child is Control and child.name == "bg":
			child.visible = false

	# 1. Try to find the root control from existing scene nodes
	if hud_root == null:
		hud_root = get_node_or_null("HUDRoot") as Control

	# 2. If hud_root is not directly attached (e.g. attached to Player Stat in player.tscn),
	#    dynamically instantiate the user's customized player_stat_hud.tscn!
	if hud_root == null:
		var scene_res := load("res://scenes/player/player_stat_hud.tscn") as PackedScene
		if scene_res:
			var inst := scene_res.instantiate()
			# Hide preview bg on instantiated scene if present
			if inst.has_node("bg"):
				inst.get_node("bg").visible = false
			var inst_hud_root := inst.get_node_or_null("HUDRoot") as Control
			if inst_hud_root:
				inst_hud_root.owner = null
				inst.remove_child(inst_hud_root)
				add_child(inst_hud_root)
				hud_root = inst_hud_root

			# Copy all customized inspector properties from player_stat_hud.tscn
			if inst is CanvasLayer:
				player_cam_pos = inst.player_cam_pos
				player_cam_look = inst.player_cam_look
				player_cam_size = inst.player_cam_size
				follower_cam_pos = inst.follower_cam_pos
				follower_cam_look = inst.follower_cam_look
				follower_cam_size = inst.follower_cam_size
				camera_track_head = inst.camera_track_head
				player_face_offset = inst.player_face_offset
				follower_face_offset = inst.follower_face_offset
				cam_distance = inst.cam_distance
				if "action_head_look_influence" in inst:
					action_head_look_influence = inst.action_head_look_influence
				if "head_look_lerp_speed" in inst:
					head_look_lerp_speed = inst.head_look_lerp_speed
				if "player_idle_speed_scale" in inst:
					player_idle_speed_scale = inst.player_idle_speed_scale
				if "follower_idle_speed_scale" in inst:
					follower_idle_speed_scale = inst.follower_idle_speed_scale
				if "follower_duck_camera_track" in inst:
					follower_duck_camera_track = inst.follower_duck_camera_track
				if "follower_duck_face_offset" in inst:
					follower_duck_face_offset = inst.follower_duck_face_offset
				if "follower_duck_lerp_in_time" in inst:
					follower_duck_lerp_in_time = inst.follower_duck_lerp_in_time
				if "follower_duck_lerp_out_time" in inst:
					follower_duck_lerp_out_time = inst.follower_duck_lerp_out_time
				if "follower_walk_camera_track" in inst:
					follower_walk_camera_track = inst.follower_walk_camera_track
				if "follower_walk_face_offset" in inst:
					follower_walk_face_offset = inst.follower_walk_face_offset
				if "follower_walk_lerp_in_time" in inst:
					follower_walk_lerp_in_time = inst.follower_walk_lerp_in_time
				if "follower_walk_lerp_out_time" in inst:
					follower_walk_lerp_out_time = inst.follower_walk_lerp_out_time
				if "player_walk_camera_track" in inst:
					player_walk_camera_track = inst.player_walk_camera_track
				if "player_walk_face_offset" in inst:
					player_walk_face_offset = inst.player_walk_face_offset
				if "player_walk_lerp_in_time" in inst:
					player_walk_lerp_in_time = inst.player_walk_lerp_in_time
				if "player_walk_lerp_out_time" in inst:
					player_walk_lerp_out_time = inst.player_walk_lerp_out_time
				if "player_portrait_lean_enabled" in inst:
					player_portrait_lean_enabled = inst.player_portrait_lean_enabled
				if "player_portrait_lean_multiplier" in inst:
					player_portrait_lean_multiplier = inst.player_portrait_lean_multiplier
				if "player_portrait_side_tilt_multiplier" in inst:
					player_portrait_side_tilt_multiplier = inst.player_portrait_side_tilt_multiplier
				if "player_portrait_reverse_side_tilt" in inst:
					player_portrait_reverse_side_tilt = inst.player_portrait_reverse_side_tilt
				if "player_portrait_tilt_speed" in inst:
					player_portrait_tilt_speed = inst.player_portrait_tilt_speed

			inst.queue_free()

	if hud_root != null:
		# Auto-wire missing node paths by expected standard names
		if bottom_right_cluster == null:
			bottom_right_cluster = hud_root.get_node_or_null("BottomRightCluster") as Control
		if water_bar == null and bottom_right_cluster:
			water_bar = bottom_right_cluster.get_node_or_null("ResourceBars/WaterBar") as HudResourceBar
		if air_bar == null and bottom_right_cluster:
			air_bar = bottom_right_cluster.get_node_or_null("ResourceBars/AirBar") as HudResourceBar
		if debuff_label == null and bottom_right_cluster:
			debuff_label = bottom_right_cluster.get_node_or_null("ResourceBars/DebuffLabel") as Label
		if player_portrait == null and bottom_right_cluster:
			player_portrait = bottom_right_cluster.get_node_or_null("PlayerPortrait") as HudHPRing
		if player_svc == null and player_portrait:
			player_svc = player_portrait.get_node_or_null("PortraitSVC") as SubViewportContainer
		if player_viewport == null and player_svc:
			player_viewport = player_svc.get_node_or_null("PortraitViewport") as SubViewport
		if player_camera == null and player_viewport:
			player_camera = player_viewport.get_node_or_null("PortraitCamera") as Camera3D
		if follower_portrait == null and bottom_right_cluster:
			follower_portrait = bottom_right_cluster.get_node_or_null("FollowerPortrait") as HudHPRing
		if follower_svc == null and follower_portrait:
			follower_svc = follower_portrait.get_node_or_null("FollowerPortraitSVC") as SubViewportContainer
		if follower_viewport == null and follower_svc:
			follower_viewport = follower_svc.get_node_or_null("FollowerPortraitViewport") as SubViewport
		if follower_camera == null and follower_viewport:
			follower_camera = follower_viewport.get_node_or_null("FollowerPortraitCamera") as Camera3D
		if kill_rect == null:
			kill_rect = hud_root.get_node_or_null("KillCountHUD") as TextureRect
		if kill_label == null and kill_rect:
			kill_label = kill_rect.get_node_or_null("KillLabel") as Label
		if time_rect == null:
			time_rect = hud_root.get_node_or_null("TimeLimitHUD") as TextureRect
		if time_label == null and time_rect:
			time_label = time_rect.get_node_or_null("TimeLabel") as Label
		if grab_qte == null:
			grab_qte = hud_root.get_node_or_null("GrabQTE") as GrabQteHud
		if reload_qte == null:
			reload_qte = hud_root.get_node_or_null("ReloadQTE") as ReloadQteHud
		if takedown_prompt_label == null:
			takedown_prompt_label = hud_root.get_node_or_null("TakedownPrompt") as Label
		if interaction_point_hud == null:
			interaction_point_hud = hud_root.get_node_or_null("InteractionPointHUD") as InteractionPointHUD

		# Cache user's customized air bar color
		if air_bar:
			_default_air_color = air_bar.fill_color
	else:
		# Fallback: build nodes programmatically if player_stat_hud.tscn fails to load
		_build_fallback_hud()


func _build_fallback_hud() -> void:
	hud_root = Control.new()
	hud_root.name = "HUDRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)

	bottom_right_cluster = Control.new()
	bottom_right_cluster.name = "BottomRightCluster"
	bottom_right_cluster.anchors_preset = Control.PRESET_BOTTOM_RIGHT
	bottom_right_cluster.anchor_left = 1.0
	bottom_right_cluster.anchor_top = 1.0
	bottom_right_cluster.anchor_right = 1.0
	bottom_right_cluster.anchor_bottom = 1.0
	bottom_right_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(bottom_right_cluster)

	# Player Portrait
	player_portrait = HudHPRing.new()
	player_portrait.name = "PlayerPortrait"
	player_portrait.position = Vector2(-24.0 - 112.0, -24.0 - 112.0)
	player_portrait.size = Vector2(112.0, 112.0)
	player_portrait.ring_width = 7.0
	player_portrait.border_width = 2.0
	player_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_right_cluster.add_child(player_portrait)

	# Follower Portrait
	follower_portrait = HudHPRing.new()
	follower_portrait.name = "FollowerPortrait"
	follower_portrait.position = player_portrait.position + Vector2(40.0, -70.0)
	follower_portrait.size = Vector2(56.0, 56.0)
	follower_portrait.ring_width = 4.0
	follower_portrait.border_width = 1.5
	follower_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	follower_portrait.visible = false
	bottom_right_cluster.add_child(follower_portrait)

	# Resource Bars
	var res_bars := Control.new()
	res_bars.name = "ResourceBars"
	res_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_right_cluster.add_child(res_bars)

	var bar_right := player_portrait.position.x - 8.0
	var bar_left := bar_right - 200.0
	var bar_cy := player_portrait.position.y + 56.0

	water_bar = HudResourceBar.new()
	water_bar.name = "WaterBar"
	water_bar.position = Vector2(bar_left, bar_cy - 30.0 - 2.0)
	water_bar.size = Vector2(200.0, 30.0)
	water_bar.fill_color = Color("4fc3f7")
	water_bar.label_font = _font_sub
	water_bar.label_font_size = 18
	water_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_bars.add_child(water_bar)

	air_bar = HudResourceBar.new()
	air_bar.name = "AirBar"
	air_bar.position = Vector2(bar_left, bar_cy + 2.0)
	air_bar.size = Vector2(200.0, 20.0)
	air_bar.fill_color = C_AIR_NORMAL
	air_bar.label_font = _font_sub
	air_bar.label_font_size = 14
	air_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	res_bars.add_child(air_bar)

	debuff_label = Label.new()
	debuff_label.name = "DebuffLabel"
	debuff_label.position = Vector2(bar_left, air_bar.position.y + 22.0)
	debuff_label.size = Vector2(200.0, 18.0)
	debuff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	debuff_label.add_theme_font_override("font", _font_body)
	debuff_label.add_theme_font_size_override("font_size", 12)
	debuff_label.add_theme_color_override("font_outline_color", Color.BLACK)
	debuff_label.add_theme_constant_override("outline_size", 4)
	res_bars.add_child(debuff_label)

	# Kill count & time limit
	_build_fallback_counters()

	# SubViewports
	_build_fallback_portrait_viewports()


func _build_fallback_counters() -> void:
	kill_rect = TextureRect.new()
	kill_rect.name = "KillCountHUD"
	var kill_tex := preload("res://scenes/Kill_Count_Ui.png")
	kill_rect.texture = kill_tex
	kill_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	kill_rect.stretch_mode = TextureRect.STRETCH_SCALE
	var target_h := 160.0
	var kill_size := kill_tex.get_size() * (target_h / kill_tex.get_size().y)
	kill_rect.size = kill_size
	kill_rect.anchors_preset = Control.PRESET_TOP_RIGHT
	kill_rect.anchor_left = 1.0
	kill_rect.anchor_top = 0.0
	kill_rect.anchor_right = 1.0
	kill_rect.anchor_bottom = 0.0
	kill_rect.offset_left = -kill_size.x - 60
	kill_rect.offset_top = 24
	kill_rect.offset_right = -60
	kill_rect.offset_bottom = 24 + kill_size.y
	kill_rect.pivot_offset = kill_size * 0.5
	hud_root.add_child(kill_rect)

	kill_label = Label.new()
	kill_label.name = "KillLabel"
	kill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kill_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	kill_label.add_theme_font_size_override("font_size", 18)
	kill_label.add_theme_font_override("font", _font_sub)
	kill_label.add_theme_color_override("font_outline_color", Color.BLACK)
	kill_label.add_theme_constant_override("outline_size", 4)
	kill_rect.add_child(kill_label)

	time_rect = TextureRect.new()
	time_rect.name = "TimeLimitHUD"
	var time_tex := preload("res://scenes/General_Wide_UI_Box.png")
	time_rect.texture = time_tex
	time_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	time_rect.stretch_mode = TextureRect.STRETCH_SCALE
	var time_size := time_tex.get_size() * (target_h / time_tex.get_size().y) * 0.3
	time_rect.size = time_size
	time_rect.anchors_preset = Control.PRESET_TOP_RIGHT
	time_rect.anchor_left = 1.0
	time_rect.anchor_top = 0.0
	time_rect.anchor_right = 1.0
	time_rect.anchor_bottom = 0.0
	time_rect.offset_right = -kill_size.x - 72
	time_rect.offset_left = -kill_size.x - 72 - time_size.x
	time_rect.offset_top = 64
	time_rect.offset_bottom = 64 + time_size.y
	time_rect.pivot_offset = time_size * 0.5
	hud_root.add_child(time_rect)

	time_label = Label.new()
	time_label.name = "TimeLabel"
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	time_label.add_theme_font_size_override("font_size", 18)
	time_label.add_theme_font_override("font", _font_sub)
	time_label.add_theme_color_override("font_outline_color", Color.BLACK)
	time_label.add_theme_constant_override("outline_size", 4)
	time_rect.add_child(time_label)


func _build_fallback_portrait_viewports() -> void:
	# Player SubViewport
	var p_margin := player_portrait.ring_width + player_portrait.border_width + 1.0
	var p_inner := player_portrait.size.x - p_margin * 2.0

	player_svc = SubViewportContainer.new()
	player_svc.name = "PortraitSVC"
	player_svc.stretch = true
	player_svc.position = Vector2(p_margin, p_margin)
	player_svc.size = Vector2(p_inner, p_inner)
	player_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_mat := ShaderMaterial.new()
	p_mat.shader = _mask_shader
	player_svc.material = p_mat

	player_viewport = SubViewport.new()
	player_viewport.name = "PortraitViewport"
	player_viewport.size = Vector2i(int(p_inner) * 2, int(p_inner) * 2)
	player_viewport.transparent_bg = true
	player_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if Engine.is_editor_hint() else SubViewport.UPDATE_DISABLED
	player_viewport.own_world_3d = true
	player_viewport.msaa_3d = Viewport.MSAA_DISABLED if disable_portrait_msaa else Viewport.MSAA_2X
	player_svc.add_child(player_viewport)

	player_camera = Camera3D.new()
	player_camera.name = "PortraitCamera"
	player_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	player_camera.size = player_cam_size
	player_camera.near = 0.01
	player_camera.far = 10.0
	player_camera.position = player_cam_pos
	player_camera.look_at(player_cam_look)
	player_viewport.add_child(player_camera)

	_add_portrait_lighting(player_viewport)
	player_portrait.add_child(player_svc)

	# Follower SubViewport
	var f_margin := follower_portrait.ring_width + follower_portrait.border_width + 1.0
	var f_inner := follower_portrait.size.x - f_margin * 2.0

	follower_svc = SubViewportContainer.new()
	follower_svc.name = "FollowerPortraitSVC"
	follower_svc.stretch = true
	follower_svc.position = Vector2(f_margin, f_margin)
	follower_svc.size = Vector2(f_inner, f_inner)
	follower_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f_mat := ShaderMaterial.new()
	f_mat.shader = _mask_shader
	follower_svc.material = f_mat

	follower_viewport = SubViewport.new()
	follower_viewport.name = "FollowerPortraitViewport"
	follower_viewport.size = Vector2i(int(f_inner) * 2, int(f_inner) * 2)
	follower_viewport.transparent_bg = true
	follower_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if Engine.is_editor_hint() else SubViewport.UPDATE_DISABLED
	follower_viewport.own_world_3d = true
	follower_viewport.msaa_3d = Viewport.MSAA_DISABLED if disable_portrait_msaa else Viewport.MSAA_2X
	follower_svc.add_child(follower_viewport)

	follower_camera = Camera3D.new()
	follower_camera.name = "FollowerPortraitCamera"
	follower_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	follower_camera.size = follower_cam_size
	follower_camera.near = 0.01
	follower_camera.far = 10.0
	follower_camera.position = follower_cam_pos
	follower_camera.look_at(follower_cam_look)
	follower_viewport.add_child(follower_camera)

	_add_portrait_lighting(follower_viewport)
	follower_portrait.add_child(follower_svc)


func _add_portrait_lighting(vp: SubViewport) -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.rotation_degrees = Vector3(-25.0, 30.0, 0.0)
	key.light_energy = 1.3
	key.shadow_enabled = false
	vp.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.rotation_degrees = Vector3(-10.0, -45.0, 0.0)
	fill.light_energy = 0.4
	fill.shadow_enabled = false
	vp.add_child(fill)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_color = Color(0.35, 0.38, 0.42)
	env.ambient_light_energy = 0.7
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	vp.add_child(we)

# ═══════════════════════════════════════════════════════════════════════════
#                        REFERENCE LOOKUP
# ═══════════════════════════════════════════════════════════════════════════

func _find_references() -> void:
	_player = get_tree().get_first_node_in_group("player")
	if _player:
		if "gun_controller" in _player:
			_gun_controller = _player.gun_controller
		if "face_controller" in _player:
			_main_player_fc = _player.face_controller
	_follower = get_tree().get_first_node_in_group("Anchalee")
	if _follower and "face_controller" in _follower:
		_main_follower_fc = _follower.face_controller


func _refresh_references() -> void:
	if not _player or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player:
			_gun_controller = _player.gun_controller if "gun_controller" in _player else null
			_main_player_fc = _player.face_controller if "face_controller" in _player else null
	if not _follower or not is_instance_valid(_follower):
		_follower = get_tree().get_first_node_in_group("Anchalee")
		if _follower and "face_controller" in _follower:
			_main_follower_fc = _follower.face_controller

# ═══════════════════════════════════════════════════════════════════════════
#                       3D PORTRAIT HEAD CLONING
# ═══════════════════════════════════════════════════════════════════════════

func _try_setup_portraits() -> void:
	if not _player_portrait_setup and _player and is_instance_valid(_player):
		if _setup_single_portrait(_player, player_viewport, player_camera, player_cam_pos, player_cam_look, player_cam_size, true):
			_player_portrait_setup = true

	if not _follower_portrait_setup and _follower and is_instance_valid(_follower):
		if _setup_single_portrait(_follower, follower_viewport, follower_camera, follower_cam_pos, follower_cam_look, follower_cam_size, false):
			_follower_portrait_setup = true


func _setup_portraits() -> void:
	_try_setup_portraits()


func _setup_single_portrait(character: Node, sv: SubViewport, cam: Camera3D,
		cam_pos: Vector3, cam_look: Vector3, cam_sz: float, is_player: bool) -> bool:
	if not character or not is_instance_valid(character) or not sv:
		return false

	# Configure camera unconditionally with orthogonal framing facing the head
	if cam:
		cam.current = true
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.position = cam_pos
		cam.look_at(cam_look, Vector3.UP)
		cam.size = cam_sz

	# Find model root on the character
	var model_root: Node = _find_model_root(character, is_player)
	if not model_root:
		return false

	# Clear any previous model copies (including editor preview dummy)
	for child in sv.get_children():
		if child != cam and not (child is DirectionalLight3D or child is WorldEnvironment):
			child.queue_free()

	# Duplicate model into the isolated viewport
	var model_copy: Node = model_root.duplicate()
	model_copy.position = Vector3.ZERO
	# Reset inner rig node transform so any live turn-tilt/yaw on the source character is not frozen into the portrait
	var rig_node := model_copy.get_node_or_null("rig" if is_player else "rig_002") as Node3D
	if rig_node:
		rig_node.transform = Transform3D.IDENTITY
	_cleanup_portrait_model(model_copy, is_player)
	sv.add_child(model_copy)
	# Assign owner so scene-unique-name paths like %OriginalSkeleton resolve in the AnimationPlayer
	_assign_owners(model_copy)

	# Hide everything except head, hair, and collar/neck
	var head_mesh: MeshInstance3D = _hide_non_head_meshes(model_copy, is_player)
	if not head_mesh:
		return false

	# Create unique material instances to capture live face UV offsets
	if is_player:
		_p_eye_mat = _make_unique_material(head_mesh, _p_eye_idx)
		_p_mouth_mat = _make_unique_material(head_mesh, _p_mouth_idx)
		_p_src_skel = _find_skeleton(model_root)
		_p_dst_skel = _find_skeleton(model_copy)
		if _p_dst_skel:
			_p_head_idx = _p_dst_skel.find_bone("DEF-spine.006")
			if _p_head_idx == -1:
				for b in range(_p_dst_skel.get_bone_count()):
					if "head" in _p_dst_skel.get_bone_name(b).to_lower():
						_p_head_idx = b
						break
			if _p_head_idx != -1:
				_p_head_rest_rot = _p_dst_skel.get_bone_rest(_p_head_idx).basis.get_rotation_quaternion()
		_p_anim_player = _find_anim_player(model_copy)
		if _p_anim_player:
			_p_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	else:
		_f_eye_mat = _make_unique_material(head_mesh, _f_eye_idx)
		_f_mouth_mat = _make_unique_material(head_mesh, _f_mouth_idx)
		_f_src_skel = _find_skeleton(model_root)
		_f_dst_skel = _find_skeleton(model_copy)
		if _f_dst_skel:
			_f_head_idx = _f_dst_skel.find_bone("DEF-spine.006")
			if _f_head_idx == -1:
				for b in range(_f_dst_skel.get_bone_count()):
					if "head" in _f_dst_skel.get_bone_name(b).to_lower():
						_f_head_idx = b
						break
			if _f_head_idx != -1:
				_f_head_rest_rot = _f_dst_skel.get_bone_rest(_f_head_idx).basis.get_rotation_quaternion()
		_f_anim_player = _find_anim_player(model_copy)
		_f_anim_tree = _find_anim_tree(model_copy)
		if _f_anim_player:
			_f_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if _f_anim_tree:
			_f_anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_f_anim_tree.active = true
			var root_pb = _f_anim_tree.get("parameters/playback")
			if root_pb:
				root_pb.start("Idle")
		_f_cam_curr_pos = cam_pos
		_f_cam_curr_look = cam_look
		_f_cam_initialized = true

	# Start dedicated looping idle animation
	_start_portrait_idle_animation(model_copy, is_player)
	_update_portrait_cameras()

	return true


func _setup_editor_portraits() -> void:
	if not Engine.is_editor_hint():
		return

	# Setup player preview head if not present
	if player_viewport and not player_viewport.has_node("EditorPreviewHead"):
		var p_scene := load("res://scenes/player/player.tscn") as PackedScene
		if p_scene:
			var p_inst := p_scene.instantiate()
			var p_model := _find_model_root(p_inst, true)
			if p_model:
				var copy := p_model.duplicate()
				copy.name = "EditorPreviewHead"
				copy.position = Vector3.ZERO
				_cleanup_portrait_model(copy, true)
				_hide_non_head_meshes(copy, true)
				player_viewport.add_child(copy)
				_assign_owners(copy)
				_start_portrait_idle_animation(copy, true)
			p_inst.queue_free()

	# Setup follower preview head if not present
	if follower_viewport and not follower_viewport.has_node("EditorPreviewHead"):
		var f_scene := load("res://scenes/anchalee/Anchalee.tscn") as PackedScene
		if f_scene:
			var f_inst := f_scene.instantiate()
			var f_model := _find_model_root(f_inst, false)
			if f_model:
				var copy := f_model.duplicate()
				copy.name = "EditorPreviewHead"
				copy.position = Vector3.ZERO
				_cleanup_portrait_model(copy, false)
				_hide_non_head_meshes(copy, false)
				follower_viewport.add_child(copy)
				_assign_owners(copy)
				_start_portrait_idle_animation(copy, false)
			f_inst.queue_free()

	_ensure_editor_preview_skeletons()
	_sync_editor_cameras()


func _ensure_editor_preview_skeletons() -> void:
	if not Engine.is_editor_hint():
		return

	_find_references()

	if player_viewport:
		var p_prev := player_viewport.get_node_or_null("EditorPreviewHead")
		if not p_prev and not player_viewport.has_node("EditorPreviewHead"):
			_setup_editor_portraits()
			p_prev = player_viewport.get_node_or_null("EditorPreviewHead")
		if p_prev and (not _p_dst_skel or not is_instance_valid(_p_dst_skel)):
			_p_dst_skel = _find_skeleton(p_prev)
			if _p_dst_skel:
				_p_head_idx = _p_dst_skel.find_bone("DEF-spine.006")
				if _p_head_idx == -1:
					for b in range(_p_dst_skel.get_bone_count()):
						if "head" in _p_dst_skel.get_bone_name(b).to_lower():
							_p_head_idx = b
							break
				if _p_head_idx != -1:
					_p_head_rest_rot = _p_dst_skel.get_bone_rest(_p_head_idx).basis.get_rotation_quaternion()
		if p_prev and (not _p_anim_player or not is_instance_valid(_p_anim_player)):
			_p_anim_player = _find_anim_player(p_prev)
			if _p_anim_player:
				_p_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				_start_portrait_idle_animation(p_prev, true)

	if follower_viewport:
		var f_prev := follower_viewport.get_node_or_null("EditorPreviewHead")
		if not f_prev and not follower_viewport.has_node("EditorPreviewHead"):
			_setup_editor_portraits()
			f_prev = follower_viewport.get_node_or_null("EditorPreviewHead")
		if f_prev and (not _f_dst_skel or not is_instance_valid(_f_dst_skel)):
			_f_dst_skel = _find_skeleton(f_prev)
			if _f_dst_skel:
				_f_head_idx = _f_dst_skel.find_bone("DEF-spine.006")
				if _f_head_idx == -1:
					for b in range(_f_dst_skel.get_bone_count()):
						if "head" in _f_dst_skel.get_bone_name(b).to_lower():
							_f_head_idx = b
							break
				if _f_head_idx != -1:
					_f_head_rest_rot = _f_dst_skel.get_bone_rest(_f_head_idx).basis.get_rotation_quaternion()
		if f_prev and (not _f_anim_player or not is_instance_valid(_f_anim_player)):
			_f_anim_player = _find_anim_player(f_prev)
			if _f_anim_player:
				_f_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if f_prev and (not _f_anim_tree or not is_instance_valid(_f_anim_tree)):
			_f_anim_tree = _find_anim_tree(f_prev)
			if _f_anim_tree:
				_f_anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				_f_anim_tree.active = true
		if f_prev:
			_start_portrait_idle_animation(f_prev, false)


func _sync_editor_cameras() -> void:
	_ensure_editor_preview_skeletons()
	_apply_camera_settings()


func _find_model_root(character: Node, is_player: bool) -> Node:
	if is_player:
		var root := character.get_node_or_null("Re4Lom Base Rig")
		if root:
			return root
	else:
		var root := character.get_node_or_null("AnchaleeModel")
		if root:
			return root

	for child in character.get_children():
		if child is Node3D and child.find_child("Skeleton3D", true, false):
			return child
	return null


func _cleanup_portrait_model(model: Node, is_player: bool = false) -> void:
	var to_remove: Array[Node] = []
	for node in _get_all_descendants(model):
		var nname := node.name
		if ((is_player and node is AnimationTree)
				or node is Area3D or node is CollisionShape3D
				or node is CollisionPolygon3D or node is RayCast3D
				or node is NavigationAgent3D or node is AudioStreamPlayer3D
				or node is GPUParticles3D or node is BoneAttachment3D
				or node.is_class("LookAtModifier3D")
				or nname.begins_with("SpineLeanModifier")
				or nname.begins_with("AnchaleeLeanModifier")
				or nname.begins_with("AnalyticalFootIK")
				or nname == "Aim_target_head"):
			to_remove.append(node)
		elif node.get_script() and not (node is MeshInstance3D or node is Skeleton3D or node is Node3D or node is AnimationPlayer or node is AnimationTree):
			to_remove.append(node)

	for node in to_remove:
		if is_instance_valid(node) and node.get_parent():
			node.get_parent().remove_child(node)
			node.queue_free()


func _hide_non_head_meshes(model: Node, is_player: bool = false) -> MeshInstance3D:
	var head: MeshInstance3D = null
	for node in _get_all_descendants(model):
		if node is MeshInstance3D:
			var n := node.name.to_lower().strip_edges()
			if "head" in n or "face" in n:
				node.visible = true
				if head == null:
					head = node as MeshInstance3D
			elif "hair" in n:
				node.visible = true
			elif is_player:
				if "neck" in n or "suit" in n or "cloth" in n or "top" in n or "slevee" in n or "sleeve" in n or "arm" in n:
					node.visible = true
				else:
					node.visible = false
			else:
				# Follower (Anchalee):
				# Base neck/suit/clothing
				if "neck" in n or "suit" in n or "cloth" in n:
					node.visible = true
				# Specific right arm parts:
				elif n == "right slevee_001":
					node.visible = true
				# Specific left arm parts:
				elif n == "left slevee_003" or n == "left slevee_004" or n == "lower_left_arm" or n == "left_hand":
					node.visible = true
				else:
					node.visible = false
	return head


func _make_unique_material(head: MeshInstance3D, surface_idx: int) -> StandardMaterial3D:
	if surface_idx >= head.mesh.get_surface_count():
		return null
	var active := head.get_active_material(surface_idx)
	if active and active is StandardMaterial3D:
		var mat := active.duplicate() as StandardMaterial3D
		head.set_surface_override_material(surface_idx, mat)
		return mat
	return null

# ═══════════════════════════════════════════════════════════════════════════
#                          UPDATE LOOP
# ═══════════════════════════════════════════════════════════════════════════

func _update_player_hp() -> void:
	if not _player or not player_portrait:
		return
	var hp := float(_player.HP) if "HP" in _player else 0.0
	var max_hp := float(_player.MaxHP) if "MaxHP" in _player else 150.0
	player_portrait.max_value = max_hp
	player_portrait.current_value = hp

	var is_hit := _is_player_in_hit()
	var is_grabbed := _is_player_in_grab()

	if _last_player_hp >= 0.0 and hp < _last_player_hp:
		player_portrait.trigger_hit_reaction(1.0)
		_p_cam_impact_trauma = 1.0
		_p_portrait_force_update = true
	elif is_hit and not _last_player_hit_state:
		player_portrait.trigger_hit_reaction(1.0)
		_p_cam_impact_trauma = 1.0
		_p_portrait_force_update = true

	if is_grabbed != _last_player_grab_state:
		player_portrait.set_grabbed(is_grabbed)

	_last_player_hp = hp
	_last_player_hit_state = is_hit
	_last_player_grab_state = is_grabbed


func _update_bars() -> void:
	if not _player:
		if air_bar:
			air_bar.set_reload_qte(false)
		return

	# ── Water ──
	if _gun_controller and water_bar:
		var cw: float = _gun_controller.current_water
		var mw: float = _gun_controller.max_water
		water_bar.max_value = mw
		water_bar.current_value = cw
		water_bar.label_text = str(int(cw))

		if _last_water_val >= 0.0:
			if cw < _last_water_val - 0.01:
				water_bar.trigger_shot_reaction()
			elif cw > _last_water_val + 0.01:
				water_bar.trigger_reload_pulse()
		_last_water_val = cw

	# ── Reload QTE State Sync ──
	var is_reloading_qte := false
	if _player and is_instance_valid(_player):
		var sm = _player.get_node_or_null("Statemachine")
		if sm and sm.current_state and sm.current_state.name == "Reload":
			is_reloading_qte = true
	elif reload_qte and is_instance_valid(reload_qte) and reload_qte.visible and not reload_qte.resolved:
		is_reloading_qte = true

	if air_bar:
		air_bar.set_reload_qte(is_reloading_qte)

	# ── Air ──
	if _gun_controller and _gun_controller.current_gun and air_bar:
		var gun = _gun_controller.current_gun
		var air_val: float = gun.air
		var max_air: float = gun.max_air
		air_bar.max_value = max_air
		air_bar.current_value = air_val
		var pct := int((air_val / max_air) * 100.0) if max_air > 0.0 else 0
		air_bar.label_text = str(pct) + "%"

		if _last_air_val >= 0.0 and not is_reloading_qte:
			if air_val < _last_air_val - 0.01:
				air_bar.trigger_shot_reaction()
			elif air_val > _last_air_val + 0.01:
				air_bar.trigger_reload_pulse()
		_last_air_val = air_val

		# ── Air Bar SuperPump Color Interpolation ──
		var qte_node: ReloadQteHud = reload_qte if (reload_qte and is_instance_valid(reload_qte)) else (get_tree().get_first_node_in_group("reload_qte_hud") as ReloadQteHud if get_tree() else null)
		var is_superpump_holding: bool = qte_node != null and qte_node.visible and not qte_node.failed and qte_node.mode == "superpump"

		if gun is ShotgunWaterGun and gun.is_super_active:
			var cost: float = gun.super_shot_air_cost if "super_shot_air_cost" in gun else 0.0
			air_bar.fill_color = _default_air_color
			air_bar.pending_cost_value = clampf(cost, 0.0, air_val)
			air_bar.pending_cost_color = air_super_active_color
		else:
			air_bar.pending_cost_value = 0.0
			if gun.is_super_active:
				var max_dur: float = gun.super_shot_time if ("super_shot_time" in gun and gun.super_shot_time > 0.0) else 5.0
				var duration_ratio: float = clampf(gun.super_timer / max_dur, 0.0, 1.0)
				air_bar.fill_color = _default_air_color.lerp(air_super_active_color, duration_ratio)
			elif is_superpump_holding:
				var hold_ratio: float = qte_node.get_superpump_progress() if qte_node.has_method("get_superpump_progress") else clampf(qte_node.superpump_hold_time / maxf(0.0001, qte_node.superpump_required_hold), 0.0, 1.0)
				air_bar.fill_color = _default_air_color.lerp(air_super_active_color, hold_ratio)
			elif gun.is_super_ready:
				air_bar.fill_color = air_super_ready_color
			else:
				air_bar.fill_color = _default_air_color



func on_qte_prompt_hit() -> void:
	if air_bar and is_instance_valid(air_bar):
		air_bar.trigger_qte_hit_reaction()


func on_qte_prompt_miss() -> void:
	if air_bar and is_instance_valid(air_bar):
		air_bar.trigger_qte_fail_reaction()


func on_qte_reload_ended(is_perfect: bool, final_air: float) -> void:
	if air_bar and is_instance_valid(air_bar):
		_last_air_val = final_air
		var qte_node: ReloadQteHud = reload_qte if (reload_qte and is_instance_valid(reload_qte)) else (get_tree().get_first_node_in_group("reload_qte_hud") as ReloadQteHud if get_tree() else null)
		var was_failed: bool = qte_node.failed if qte_node else true
		if is_perfect:
			air_bar.trigger_qte_perfect_flash()
		elif final_air >= air_bar.max_value - 0.1:
			air_bar.trigger_qte_full_air_flash()
		elif not was_failed:
			air_bar.trigger_reload_pulse()
		else:
			air_bar.trigger_qte_fail_reaction()


func _update_follower() -> void:
	if not follower_portrait:
		return

	if _follower and is_instance_valid(_follower) and not _follower.is_dead:
		follower_portrait.visible = true
		var f_hp := float(_follower.health)
		var f_max_hp := float(_follower.max_health)
		follower_portrait.max_value = f_max_hp
		follower_portrait.current_value = f_hp

		var is_f_hit := _is_follower_in_hit()
		if _last_follower_hp >= 0.0 and f_hp < _last_follower_hp:
			follower_portrait.trigger_hit_reaction(1.0)
			_f_cam_impact_trauma = 1.0
			_f_portrait_force_update = true
		elif is_f_hit and not _last_follower_hit_state:
			follower_portrait.trigger_hit_reaction(1.0)
			_f_cam_impact_trauma = 1.0
			_f_portrait_force_update = true

		_last_follower_hp = f_hp
		_last_follower_hit_state = is_f_hit
	else:
		follower_portrait.visible = false


func _update_debuff() -> void:
	if not debuff_label or not _gun_controller:
		return
	if not _gun_controller.current_gun:
		debuff_label.text = ""
		return

	var gun = _gun_controller.current_gun
	var air_pct: float = gun.air / gun.max_air if gun.max_air > 0.0 else 0.0

	var lang := "en"
	var gm: Node = get_tree().root.get_node_or_null("GameManager") if (get_tree() and get_tree().root) else null
	if gm and "selected_language" in gm:
		lang = str(gm.selected_language)

	var new_text := ""
	var color := Color.WHITE

	if air_pct <= 0.3:
		new_text = "-15% dmg" if lang == "en" else "-15% พลังโจมตี"
		color = Color(1.0, 0.3, 0.3)
	elif air_pct < 0.5:
		new_text = "-10% dmg" if lang == "en" else "-10% พลังโจมตี"
		color = Color(1.0, 0.6, 0.0)
	else:
		new_text = "+50% focus spd" if lang == "en" else "+50% ความเร็วโฟกัส"
		color = Color(0.2, 0.9, 0.5)

	if new_text != _last_debuff_text:
		_last_debuff_text = new_text
		debuff_label.text = new_text
		debuff_label.add_theme_color_override("font_color", color)

		if new_text != "":
			if debuff_label.pivot_offset == Vector2.ZERO:
				debuff_label.pivot_offset = debuff_label.size * 0.5
			debuff_label.scale = Vector2.ZERO
			debuff_label.modulate.a = 0.0
			var tw := create_tween().set_parallel(true)
			tw.tween_property(debuff_label, "scale", Vector2.ONE, 0.25) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(debuff_label, "modulate:a", 1.0, 0.15)
		else:
			var tw := create_tween()
			tw.tween_property(debuff_label, "modulate:a", 0.0, 0.2)


func _update_counters() -> void:
	var lang := "en"
	var gm: Node = get_tree().root.get_node_or_null("GameManager") if (get_tree() and get_tree().root) else null
	if gm and "selected_language" in gm:
		lang = str(gm.selected_language)

	if kill_label and gm:
		var phase: int = int(gm.get("game_phase")) if "game_phase" in gm else 0
		match phase:
			0: # FIRST_WAVE
				var kills: int = int(gm.get("first_wave_kills")) if "first_wave_kills" in gm else int(gm.get("kill_count"))
				var limit: int = int(gm.get("first_wave_target")) if "first_wave_target" in gm else (8 if gm.get("difficulty") == 1 else 10)
				kill_label.text = ("กำจัด: %d/%d" if lang == "th" else "Kills: %d/%d") % [kills, limit]
				kill_label.add_theme_font_size_override("font_size", 28)
				kill_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			1: # MEET_MERCHANT
				kill_label.text = "ไปพบพ่อค้าลึกลับ\nในตรอก" if lang == "th" else "Go meet the\nmysterious merchant\nin the alley"
				kill_label.add_theme_font_size_override("font_size", 14)
				kill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			2: # FINAL_WAVE
				var kills: int = int(gm.get("final_wave_kills")) if "final_wave_kills" in gm else 0
				var limit: int = int(gm.get("final_wave_target")) if "final_wave_target" in gm else (10 if gm.get("difficulty") == 1 else 12)
				kill_label.text = ("กำจัดรอบสุดท้าย:\n%d/%d" if lang == "th" else "Final Kills:\n%d/%d") % [kills, limit]
				kill_label.add_theme_font_size_override("font_size", 20)
				kill_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if time_label and gm:
		var elapsed: float = float(gm.get("survival_time_elapsed")) if "survival_time_elapsed" in gm else 0.0
		var limit_t: float = float(gm.get("SURVIVAL_LIMIT")) if "SURVIVAL_LIMIT" in gm else 0.0
		var left := maxf(0.0, limit_t - elapsed)
		var mins := int(left) / 60
		var secs := int(left) % 60
		var time_str := "%02d:%02d" % [mins, secs]
		time_label.text = ("เวลา: " if lang == "th" else "TIME: ") + time_str


func _sync_faces() -> void:
	# ── Player ──
	if _main_player_fc and _main_player_fc.head_mesh:
		var main_head: MeshInstance3D = _main_player_fc.head_mesh
		_copy_uv(main_head, _p_eye_idx, _p_eye_mat)
		_copy_uv(main_head, _p_mouth_idx, _p_mouth_mat)

	# ── Follower ──
	if _main_follower_fc and "head_mesh" in _main_follower_fc and _main_follower_fc.head_mesh:
		var main_head: MeshInstance3D = _main_follower_fc.head_mesh
		_copy_uv(main_head, _f_eye_idx, _f_eye_mat)
		_copy_uv(main_head, _f_mouth_idx, _f_mouth_mat)


func _copy_uv(src_mesh: MeshInstance3D, surface_idx: int, dst_mat: StandardMaterial3D) -> void:
	if not dst_mat or not src_mesh:
		return
	var src_mat := src_mesh.get_active_material(surface_idx) as StandardMaterial3D
	if src_mat:
		dst_mat.uv1_offset = src_mat.uv1_offset
		dst_mat.uv1_scale = src_mat.uv1_scale


# ═══════════════════════════════════════════════════════════════════════════
#             ISOLATED PORTRAIT IDLE ANIMATION & HEAD ROTATION MIMIC
# ═══════════════════════════════════════════════════════════════════════════

func _start_portrait_idle_animation(model: Node, is_player: bool) -> void:
	if not model or not is_instance_valid(model):
		return

	if not is_player:
		var anim_tree := _find_anim_tree(model)
		if anim_tree:
			anim_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			anim_tree.active = true
			var root_pb = anim_tree.get("parameters/playback")
			if root_pb:
				root_pb.start("Idle")
			return

	var anim_player := _find_anim_player(model)
	if not anim_player:
		return

	var target_anim := ""
	if is_player:
		# Prefer Leon's pistol idle animation
		target_anim = "Gun_idle/pis_idle"
		if not anim_player.has_animation(target_anim):
			for a in anim_player.get_animation_list():
				var a_low := a.to_lower()
				if "idle" in a_low:
					target_anim = a
					break
	else:
		# Fallback to Anchalee's IDLE animation
		target_anim = "IDLE "
		if not anim_player.has_animation(target_anim):
			for a in anim_player.get_animation_list():
				var a_low := a.to_lower()
				if "idle" in a_low:
					target_anim = a
					break

	if target_anim != "" and anim_player.has_animation(target_anim):
		var anim := anim_player.get_animation(target_anim)
		if anim:
			anim.loop_mode = Animation.LOOP_LINEAR
		anim_player.play(target_anim)


func _ensure_portrait_viewport_perf() -> void:
	if Engine.is_editor_hint():
		return
	if player_viewport and is_instance_valid(player_viewport):
		if disable_portrait_msaa and player_viewport.msaa_3d != Viewport.MSAA_DISABLED:
			player_viewport.msaa_3d = Viewport.MSAA_DISABLED
		if not _portrait_perf_configured and enable_portrait_throttling:
			player_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if follower_viewport and is_instance_valid(follower_viewport):
		if disable_portrait_msaa and follower_viewport.msaa_3d != Viewport.MSAA_DISABLED:
			follower_viewport.msaa_3d = Viewport.MSAA_DISABLED
		if not _portrait_perf_configured and enable_portrait_throttling:
			follower_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if (player_viewport != null) or (follower_viewport != null):
		_portrait_perf_configured = true


func _tick_portrait_viewports(delta: float) -> void:
	var p_visible := player_viewport != null and is_instance_valid(player_viewport) \
			and (player_portrait == null or player_portrait.visible)
	var f_visible := follower_viewport != null and is_instance_valid(follower_viewport) \
			and follower_portrait != null and follower_portrait.visible \
			and _follower != null and is_instance_valid(_follower)

	if not enable_portrait_throttling:
		_sync_player_head_rotation(delta, p_visible, f_visible)
		_apply_camera_settings(delta, p_visible, f_visible)
		if player_viewport and is_instance_valid(player_viewport):
			player_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if p_visible else SubViewport.UPDATE_DISABLED
		if follower_viewport and is_instance_valid(follower_viewport):
			follower_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if f_visible else SubViewport.UPDATE_DISABLED
		return

	var base_interval := 1.0 / clampf(portrait_update_fps, 5.0, 60.0)
	if not _portrait_stagger_init:
		_portrait_stagger_init = true
		_p_portrait_accum = base_interval
		_f_portrait_accum = base_interval * 0.5

	_p_portrait_accum += delta
	_f_portrait_accum += delta

	var p_interval := minf(base_interval, 1.0 / 30.0) if _p_cam_impact_trauma > 0.05 else base_interval
	var f_interval := minf(base_interval, 1.0 / 30.0) if _f_cam_impact_trauma > 0.05 else base_interval

	if p_visible and (_p_portrait_force_update or _p_portrait_accum >= p_interval):
		var p_dt := maxf(_p_portrait_accum, delta)
		_p_portrait_accum = 0.0
		_p_portrait_force_update = false
		_sync_player_head_rotation(p_dt, true, false)
		_apply_camera_settings(p_dt, true, false)
		player_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif not p_visible and player_viewport and is_instance_valid(player_viewport):
		player_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	if f_visible and (_f_portrait_force_update or _f_portrait_accum >= f_interval):
		var f_dt := maxf(_f_portrait_accum, delta)
		_f_portrait_accum = 0.0
		_f_portrait_force_update = false
		_sync_player_head_rotation(f_dt, false, true)
		_apply_camera_settings(f_dt, false, true)
		follower_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif not f_visible and follower_viewport and is_instance_valid(follower_viewport):
		follower_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _sync_player_head_rotation(delta: float, do_player: bool = true, do_follower: bool = true) -> void:
	# 1. Advance portrait idle animations manually (SubViewport does not auto-tick AnimationPlayers/AnimationTrees)
	if do_player and _p_anim_player and is_instance_valid(_p_anim_player):
		if not _p_anim_player.is_playing():
			_start_portrait_idle_animation(_p_anim_player.get_parent(), true)
		var target_speed := player_idle_speed_scale
		if _is_player_sprinting():
			target_speed = player_sprint_idle_speed_scale
		elif _is_player_moving():
			target_speed = player_walk_idle_speed_scale
		_current_player_idle_speed = lerpf(_current_player_idle_speed, target_speed, minf(1.0, delta * 8.0))
		_p_anim_player.advance(delta * _current_player_idle_speed)

	if do_follower:
		var is_duck := _is_follower_ducking()
		var is_getup := _is_follower_getting_up()
		var is_walk := _is_follower_walking()

		if _f_anim_tree and is_instance_valid(_f_anim_tree):
			if not _f_anim_tree.active:
				_f_anim_tree.active = true

			var portrait_pb: AnimationNodeStateMachinePlayback = _f_anim_tree.get("parameters/playback")
			var portrait_idle_pb: AnimationNodeStateMachinePlayback = _f_anim_tree.get("parameters/Idle/Idle_Loop/playback")

			if is_duck:
				_f_anim_tree.set("parameters/conditions/Duck_End", false)
				if portrait_pb:
					var curr := String(portrait_pb.get_current_node())
					if curr != "Duck" and curr != "Duck Start" and curr != "Duck Loop":
						if curr != "GetupAct 1" and curr != "GetupAct 2":
							portrait_pb.travel("Duck")
			elif is_getup:
				_f_anim_tree.set("parameters/conditions/Duck_End", true)
				if portrait_pb:
					var curr := String(portrait_pb.get_current_node())
					if curr in ["Duck", "Duck Start", "Duck Loop"]:
						portrait_pb.travel("GetupAct 1")
			elif is_walk:
				_f_anim_tree.set("parameters/conditions/Duck_End", true)
				if portrait_pb:
					var curr := String(portrait_pb.get_current_node())
					if curr != "Walk":
						portrait_pb.travel("Walk")
			else:
				# Standing Idle
				_f_anim_tree.set("parameters/conditions/Duck_End", true)
				if portrait_pb:
					var curr := String(portrait_pb.get_current_node())
					if curr in ["Duck", "Duck Start", "Duck Loop"]:
						portrait_pb.travel("GetupAct 1")
					elif curr != "Idle" and curr != "GetupAct 1" and curr != "GetupAct 2":
						portrait_pb.travel("Idle")

				# If real Anchalee is performing IDLE_HeadTurn, ensure portrait Idle_Loop transitions/blends into IDLE_HeadTurn
				if portrait_pb and String(portrait_pb.get_current_node()) == "Idle" and portrait_idle_pb:
					var real_anim_name := ""
					if _follower and "current_anim_name" in _follower:
						real_anim_name = _follower.current_anim_name
					elif _follower:
						var real_tree = _follower.get_node_or_null("AnchaleeModel/AnimationTree") as AnimationTree
						if real_tree:
							var r_idle_pb = real_tree.get("parameters/Idle/Idle_Loop/playback")
							if r_idle_pb:
								real_anim_name = String(r_idle_pb.get_current_node()).strip_edges()

					if real_anim_name == "IDLE_HeadTurn":
						var curr_idle_node := String(portrait_idle_pb.get_current_node()).strip_edges()
						if curr_idle_node != "IDLE_HeadTurn":
							portrait_idle_pb.travel("IDLE_HeadTurn ")

			_f_anim_tree.advance(delta * follower_idle_speed_scale)
		elif _f_anim_player and is_instance_valid(_f_anim_player):
			var target_anim := "IDLE "
			if is_duck:
				target_anim = "Ducking "
			elif is_getup:
				target_anim = "Ducking get up"
			elif is_walk:
				target_anim = "Walk "

			if _f_anim_player.current_animation != target_anim:
				if _f_anim_player.has_animation(target_anim):
					var anim := _f_anim_player.get_animation(target_anim)
					if anim and (is_duck or is_walk):
						anim.loop_mode = Animation.LOOP_LINEAR
					_f_anim_player.play(target_anim, 0.2)
			elif not _f_anim_player.is_playing():
				_f_anim_player.play(target_anim)

			_f_anim_player.advance(delta * follower_idle_speed_scale)

	# 2. Mimic the player's real-time head look rotation (from HeadLookAt / glance) & Lean/Tilt
	# Zero bone position translation is applied — the body and camera remain 100% stationary
	if do_player and _p_src_skel and _p_dst_skel and is_instance_valid(_p_src_skel) and is_instance_valid(_p_dst_skel) and _p_head_idx != -1:
		# ── Procedural Lean & Tilt during Movement, Mouse Turning & Sprinting ──
		if player_portrait_lean_enabled and _player and is_instance_valid(_player):
			var target_tilt_x := 0.0
			var target_tilt_z := 0.0
			if not _p_lean_modifier or not is_instance_valid(_p_lean_modifier):
				_p_lean_modifier = _player.find_child("SpineLeanModifier", true, false)
			if _p_lean_modifier and is_instance_valid(_p_lean_modifier):
				target_tilt_x = float(_p_lean_modifier.get("current_tilt_x"))
				target_tilt_z = float(_p_lean_modifier.get("current_tilt_z"))
			else:
				var p_basis: Basis = _player.global_transform.basis
				var p_vel: Vector3 = _player.velocity if "velocity" in _player else Vector3.ZERO
				var local_vel := p_basis.inverse() * p_vel
				var ang_vel: float = _player.angular_velocity if "angular_velocity" in _player else 0.0
				target_tilt_x = clampf(-local_vel.z * 0.02, -0.15, 0.15)
				target_tilt_z = clampf(-local_vel.x * 0.02 - ang_vel * 0.04, -0.20, 0.20)

			var tilt_dir: float = -1.0 if player_portrait_reverse_side_tilt else 1.0
			var p_tilt_weight = clampf(1.0 - exp(-player_portrait_tilt_speed * delta), 0.0, 1.0)
			_p_current_tilt_x = lerpf(_p_current_tilt_x, target_tilt_x * player_portrait_lean_multiplier, p_tilt_weight)
			_p_current_tilt_z = lerpf(_p_current_tilt_z, target_tilt_z * player_portrait_lean_multiplier * player_portrait_side_tilt_multiplier * tilt_dir, p_tilt_weight)

			# Apply tilt to spine, chest, and shoulder bones
			_apply_tilt_to_portrait_bone(_p_dst_skel, "DEF-spine", _p_current_tilt_x * 1.0, _p_current_tilt_z * 1.0)
			_apply_tilt_to_portrait_bone(_p_dst_skel, "DEF-spine.003", _p_current_tilt_x * 0.6, _p_current_tilt_z * 0.6)
			_apply_tilt_to_portrait_bone(_p_dst_skel, "ORG-shoulder.L", _p_current_tilt_x * 0.5, _p_current_tilt_z * 0.5)
			_apply_tilt_to_portrait_bone(_p_dst_skel, "ORG-shoulder.R", _p_current_tilt_x * 0.5, _p_current_tilt_z * 0.5)

		# ── Head Look-At & Glance Sync ──
		if _p_head_rest_rot == Quaternion.IDENTITY:
			_p_head_rest_rot = _p_dst_skel.get_bone_rest(_p_head_idx).basis.get_rotation_quaternion()

		var head_rot := _p_src_skel.get_bone_pose_rotation(_p_head_idx)
		if _p_current_head_rot == Quaternion.IDENTITY:
			_p_current_head_rot = head_rot

		# Reduce head look-at influence by 50% when takedown or grab success (player win QTE) are active
		var is_action := _is_player_takedown_active() or _is_player_grab_success_active()
		var target_influence: float = action_head_look_influence if is_action else 1.0

		_current_head_look_influence = move_toward(_current_head_look_influence, target_influence, head_look_lerp_speed * delta)

		var target_rot := _p_head_rest_rot.slerp(head_rot, _current_head_look_influence)
		_p_current_head_rot = _p_current_head_rot.slerp(target_rot, minf(1.0, head_look_lerp_speed * delta))
		_p_dst_skel.set_bone_pose_rotation(_p_head_idx, _p_current_head_rot)

	# 3. Mimic the follower's real-time head look rotation (from LookAtModifier3D / glance)
	# Zero bone position translation is applied — the body and camera remain 100% stationary
	if do_follower and _f_src_skel and _f_dst_skel and is_instance_valid(_f_src_skel) and is_instance_valid(_f_dst_skel) and _f_head_idx != -1:
		if _f_head_rest_rot == Quaternion.IDENTITY:
			_f_head_rest_rot = _f_dst_skel.get_bone_rest(_f_head_idx).basis.get_rotation_quaternion()

		var f_head_rot := _f_src_skel.get_bone_pose_rotation(_f_head_idx)
		if _f_current_head_rot == Quaternion.IDENTITY:
			_f_current_head_rot = f_head_rot

		# Reduce head look-at influence during action states (ducking, getting up)
		var is_f_action := _is_follower_ducking() or _is_follower_getting_up()
		var target_influence: float = follower_action_head_look_influence if is_f_action else 1.0

		_f_current_head_look_influence = move_toward(_f_current_head_look_influence, target_influence, follower_head_look_lerp_speed * delta)

		var target_rot := _f_head_rest_rot.slerp(f_head_rot, _f_current_head_look_influence)
		_f_current_head_rot = _f_current_head_rot.slerp(target_rot, minf(1.0, follower_head_look_lerp_speed * delta))
		_f_dst_skel.set_bone_pose_rotation(_f_head_idx, _f_current_head_rot)


func _is_follower_ducking() -> bool:
	if not _follower or not is_instance_valid(_follower):
		return false
	var sm = _follower.get_node_or_null("StateMachine")
	if sm and sm.get("current_state"):
		var sname: String = sm.current_state.name
		if sname in ["AnchaleeStateDuck", "Duck", "AnchaleeStateJink", "Jink"]:
			return true
	var fc = _follower.get_node_or_null("AnchaleeFaceController")
	if fc and fc.get("is_ducking"):
		return true
	return false


func _is_follower_getting_up() -> bool:
	if not _follower or not is_instance_valid(_follower):
		return false
	var sm = _follower.get_node_or_null("StateMachine")
	if sm and sm.get("current_state"):
		var sname: String = sm.current_state.name
		if sname in ["AnchaleeStateGetUp", "GetUp"]:
			return true
	return false


func _is_follower_walking() -> bool:
	if not _follower or not is_instance_valid(_follower):
		return false
	var sm = _follower.get_node_or_null("StateMachine")
	if sm and sm.get("current_state"):
		var sname: String = sm.current_state.name
		if sname in ["AnchaleeStateWalk", "Walk"]:
			return true
	var anim_tree = _follower.get_node_or_null("AnchaleeModel/AnimationTree") as AnimationTree
	if anim_tree and anim_tree.active:
		var root_pb = anim_tree.get("parameters/playback")
		if root_pb and String(root_pb.get_current_node()).strip_edges() == "Walk":
			return true
	return false


func _is_player_takedown_active() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state"):
		if sm.current_state.name == "Takedown":
			return true
	if "anim" in _player and _player.anim:
		var root_pb = _player.anim.get("parameters/playback")
		if root_pb:
			var curr := String(root_pb.get_current_node())
			if curr in ["Takedown", "TD"]:
				return true
	return false


func _is_player_grab_success_active() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state"):
		if sm.current_state.name == "Grab":
			var grab_state = sm.current_state
			if "last_anim" in grab_state and grab_state.last_anim == "Grab/Win":
				return true
	if "anim" in _player and _player.anim:
		var grab_pb = _player.anim.get("parameters/Grab/playback")
		if grab_pb and String(grab_pb.get_current_node()) == "Win":
			return true
	return false


func _is_player_sprinting() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state") and sm.current_state.name == "Sprint":
		return true
	if _p_lean_modifier and is_instance_valid(_p_lean_modifier) and _p_lean_modifier.get("is_sprinting"):
		return true
	return false


func _is_player_in_hit() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state") and sm.current_state.name == "Get_hit":
		return true
	return false


func _is_player_in_grab() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state") and sm.current_state.name == "Grab":
		var grab_state = sm.current_state
		if "is_exiting" in grab_state and grab_state.is_exiting:
			if "last_anim" in grab_state and grab_state.last_anim == "Grab/Win":
				return false
		return true
	return false


func _is_follower_in_hit() -> bool:
	if not _follower or not is_instance_valid(_follower):
		return false
	var sm = _follower.get_node_or_null("StateMachine")
	if sm and sm.get("current_state"):
		var sname: String = sm.current_state.name
		if sname in ["AnchaleeStateHit", "Hit"]:
			return true
	return false


func _is_player_moving() -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	if _player.get("velocity") is Vector3 and _player.velocity.length_squared() > 0.05:
		return true
	var sm = _player.get_node_or_null("Statemachine")
	if sm and sm.get("current_state"):
		var sname: String = sm.current_state.name
		if sname in ["Walk", "Run", "Sprint", "Movement", "Move"]:
			return true
	return false


func _sync_portrait_poses(_delta: float) -> void:
	pass


func _on_camera_setting_changed() -> void:
	if not is_inside_tree():
		return

	_find_references()

	if Engine.is_editor_hint():
		_ensure_editor_preview_skeletons()

	_apply_camera_settings()

	if Engine.is_editor_hint():
		if player_viewport:
			player_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if follower_viewport:
			follower_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_p_portrait_force_update = true
		_f_portrait_force_update = true
	if player_svc:
		player_svc.queue_redraw()
	if follower_svc:
		follower_svc.queue_redraw()


func _apply_camera_settings(delta: float = 0.0, do_player: bool = true, do_follower: bool = true) -> void:
	# ── Player Portrait Camera ──
	if do_player and player_camera:
		player_camera.current = true
		player_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		player_camera.size = player_cam_size

		var is_p_walking := _is_player_moving()

		# Establish player idle base camera position
		var p_idle_base_pos: Vector3
		var p_idle_base_look: Vector3
		if camera_track_head and _p_dst_skel and is_instance_valid(_p_dst_skel) and _p_head_idx != -1:
			var head_pose: Transform3D = _p_dst_skel.get_bone_global_pose(_p_head_idx)
			var head_pos: Vector3 = _p_dst_skel.global_transform * head_pose.origin
			var face_center: Vector3 = head_pos + player_face_offset
			p_idle_base_pos = Vector3(face_center.x, face_center.y, face_center.z - cam_distance)
			p_idle_base_look = Vector3(face_center.x, face_center.y, face_center.z)
		else:
			p_idle_base_pos = player_cam_pos
			p_idle_base_look = player_cam_look

		var target_p_offset := player_walk_face_offset if is_p_walking else Vector3.ZERO
		var p_lerp_time := player_walk_lerp_in_time if is_p_walking else player_walk_lerp_out_time
		var p_blend_weight: float = 1.0 - exp(- (5.0 / maxf(0.01, p_lerp_time)) * delta) if delta > 0.0 else 1.0
		_p_current_walk_offset = _p_current_walk_offset.lerp(target_p_offset, p_blend_weight)

		var target_pos: Vector3
		var target_look: Vector3

		# When active movement tracking is enabled, track active head bone during movement
		# When returning to idle, target directly toward p_idle_base_pos + walk offset
		var should_track_p_active_head := (player_walk_camera_track and is_p_walking)

		if (camera_track_head or should_track_p_active_head) and _p_dst_skel and is_instance_valid(_p_dst_skel) and _p_head_idx != -1:
			var head_pose: Transform3D = _p_dst_skel.get_bone_global_pose(_p_head_idx)
			var head_pos: Vector3 = _p_dst_skel.global_transform * head_pose.origin
			var face_center: Vector3 = head_pos + player_face_offset + _p_current_walk_offset
			target_pos = Vector3(face_center.x, face_center.y, face_center.z - cam_distance)
			target_look = Vector3(face_center.x, face_center.y, face_center.z)
		else:
			target_pos = p_idle_base_pos + _p_current_walk_offset
			target_look = p_idle_base_look + _p_current_walk_offset

		if not _p_cam_initialized or Engine.is_editor_hint() or delta <= 0.0:
			_p_cam_curr_pos = target_pos
			_p_cam_curr_look = target_look
			_p_cam_initialized = true
			_p_last_active_state = "idle"
			_p_current_walk_offset = target_p_offset
		else:
			if is_p_walking:
				_p_last_active_state = "walk"
			else:
				if _p_last_active_state == "walk":
					if _p_cam_curr_pos.distance_to(target_pos) < 0.001 and _p_current_walk_offset.distance_to(Vector3.ZERO) < 0.001:
						_p_cam_curr_pos = target_pos
						_p_cam_curr_look = target_look
						_p_last_active_state = "idle"

			_p_cam_curr_pos = _p_cam_curr_pos.lerp(target_pos, p_blend_weight)
			_p_cam_curr_look = _p_cam_curr_look.lerp(target_look, p_blend_weight)

		# Process 3D impact shake trauma for player
		if _p_cam_impact_trauma > 0.0:
			_p_cam_impact_trauma = maxf(0.0, _p_cam_impact_trauma - delta * 4.0)
			var impact_intensity := _p_cam_impact_trauma * _p_cam_impact_trauma * 0.04
			_p_cam_impact_offset = Vector3(
				randf_range(-1.0, 1.0) * impact_intensity,
				randf_range(-1.0, 1.0) * impact_intensity,
				randf_range(-0.5, 0.5) * impact_intensity
			)
		elif _is_player_in_grab():
			_p_cam_impact_offset = Vector3(
				randf_range(-0.005, 0.005),
				randf_range(-0.005, 0.005),
				-0.012
			)
		else:
			_p_cam_impact_offset = Vector3.ZERO

		player_camera.position = _p_cam_curr_pos + _p_cam_impact_offset
		player_camera.look_at(_p_cam_curr_look + Vector3(_p_cam_impact_offset.x * 0.5, _p_cam_impact_offset.y * 0.5, 0.0), Vector3.UP)

	# ── Follower Portrait Camera ──
	if do_follower and follower_camera:
		follower_camera.current = true
		follower_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		follower_camera.size = follower_cam_size
		var portrait_pb: AnimationNodeStateMachinePlayback = _f_anim_tree.get("parameters/playback") if (_f_anim_tree and is_instance_valid(_f_anim_tree)) else null
		var curr_node := String(portrait_pb.get_current_node()) if portrait_pb else ""
		var is_duck_crouched := curr_node in ["Duck", "Duck Start", "Duck Loop", "GetupAct 1"]
		var is_walking_state := (curr_node == "Walk") or _is_follower_walking()
		var is_getup_act2 := (curr_node == "GetupAct 2")
		if is_duck_crouched or is_getup_act2:
			is_walking_state = false
		
		# Determine the idle base camera anchor
		var f_idle_base_pos: Vector3
		var f_idle_base_look: Vector3
		if camera_track_head and _f_dst_skel and is_instance_valid(_f_dst_skel) and _f_head_idx != -1:
			var head_pose: Transform3D = _f_dst_skel.get_bone_global_pose(_f_head_idx)
			var head_pos: Vector3 = _f_dst_skel.global_transform * head_pose.origin
			var face_center: Vector3 = head_pos + follower_face_offset
			f_idle_base_pos = Vector3(face_center.x, face_center.y, face_center.z - cam_distance)
			f_idle_base_look = Vector3(face_center.x, face_center.y, face_center.z)
		else:
			f_idle_base_pos = follower_cam_pos
			f_idle_base_look = follower_cam_look

		var target_f_offset := Vector3.ZERO
		var f_lerp_time: float = follower_walk_lerp_out_time
		if is_duck_crouched:
			target_f_offset = follower_duck_face_offset
			f_lerp_time = follower_duck_lerp_in_time
		elif is_getup_act2:
			target_f_offset = Vector3.ZERO
			f_lerp_time = follower_duck_lerp_out_time
		elif is_walking_state:
			target_f_offset = follower_walk_face_offset
			f_lerp_time = follower_walk_lerp_in_time
		else:
			if _f_last_active_state == "duck":
				f_lerp_time = follower_duck_lerp_out_time
			elif _f_last_active_state == "walk":
				f_lerp_time = follower_walk_lerp_out_time
		
		var f_blend_weight: float = 1.0 - exp(- (5.0 / maxf(0.01, f_lerp_time)) * delta) if delta > 0.0 else 1.0
		_f_current_action_offset = _f_current_action_offset.lerp(target_f_offset, f_blend_weight)
		
		var target_pos: Vector3
		var target_look: Vector3

		# When active crouch tracking is enabled during Duck/Crouch, track the active crouched head bone
		# When returning to idle (GetupAct 2 or lerp-out), target directly toward f_idle_base_pos + offset
		var should_track_active_head := (follower_duck_camera_track and is_duck_crouched) \
			or (follower_walk_camera_track and is_walking_state)

		if (camera_track_head or should_track_active_head) and _f_dst_skel and is_instance_valid(_f_dst_skel) and _f_head_idx != -1:
			var head_pose: Transform3D = _f_dst_skel.get_bone_global_pose(_f_head_idx)
			var head_pos: Vector3 = _f_dst_skel.global_transform * head_pose.origin
			var face_center: Vector3 = head_pos + follower_face_offset + _f_current_action_offset
			target_pos = Vector3(face_center.x, face_center.y, face_center.z - cam_distance)
			target_look = Vector3(face_center.x, face_center.y, face_center.z)
		else:
			target_pos = f_idle_base_pos + _f_current_action_offset
			target_look = f_idle_base_look + _f_current_action_offset
			
		if not _f_cam_initialized or Engine.is_editor_hint() or delta <= 0.0:
			_f_cam_curr_pos = target_pos
			_f_cam_curr_look = target_look
			_f_cam_initialized = true
			_f_last_active_state = "idle"
			_f_current_action_offset = target_f_offset
		else:
			if is_duck_crouched or is_getup_act2:
				_f_last_active_state = "duck"
			elif is_walking_state:
				_f_last_active_state = "walk"
			else:
				if _f_last_active_state == "duck" or _f_last_active_state == "walk":
					if _f_cam_curr_pos.distance_to(target_pos) < 0.001 and _f_current_action_offset.distance_to(Vector3.ZERO) < 0.001:
						_f_cam_curr_pos = target_pos
						_f_cam_curr_look = target_look
						_f_last_active_state = "idle"
			
			_f_cam_curr_pos = _f_cam_curr_pos.lerp(target_pos, f_blend_weight)
			_f_cam_curr_look = _f_cam_curr_look.lerp(target_look, f_blend_weight)
			
		# Process 3D impact shake trauma for follower
		if _f_cam_impact_trauma > 0.0:
			_f_cam_impact_trauma = maxf(0.0, _f_cam_impact_trauma - delta * 4.0)
			var f_impact_intensity := _f_cam_impact_trauma * _f_cam_impact_trauma * 0.04
			_f_cam_impact_offset = Vector3(
				randf_range(-1.0, 1.0) * f_impact_intensity,
				randf_range(-1.0, 1.0) * f_impact_intensity,
				randf_range(-0.5, 0.5) * f_impact_intensity
			)
		else:
			_f_cam_impact_offset = Vector3.ZERO

		follower_camera.position = _f_cam_curr_pos + _f_cam_impact_offset
		follower_camera.look_at(_f_cam_curr_look + Vector3(_f_cam_impact_offset.x * 0.5, _f_cam_impact_offset.y * 0.5, 0.0), Vector3.UP)


func _update_portrait_cameras(delta: float = 0.0) -> void:
	_apply_camera_settings(delta)


func _apply_tilt_to_portrait_bone(skeleton: Skeleton3D, bone_name: String, tilt_x: float, tilt_z: float) -> void:
	if not skeleton or not is_instance_valid(skeleton):
		return
	if abs(tilt_x) < 0.0001 and abs(tilt_z) < 0.0001:
		return
	var bone_idx := skeleton.find_bone(bone_name)
	if bone_idx == -1:
		return
	var group_tilt_basis := Basis.from_euler(Vector3(tilt_x, 0.0, tilt_z))
	var pose := skeleton.get_bone_pose(bone_idx)
	var parent_idx := skeleton.get_bone_parent(bone_idx)
	var local_tilt_basis: Basis
	if parent_idx == -1:
		local_tilt_basis = group_tilt_basis
	else:
		var parent_global_pose := skeleton.get_bone_global_pose(parent_idx)
		local_tilt_basis = parent_global_pose.basis.inverse() * group_tilt_basis * parent_global_pose.basis
	pose.basis = (local_tilt_basis * pose.basis).orthonormalized()
	skeleton.set_bone_pose(bone_idx, pose)


func _find_skeleton(root: Node) -> Skeleton3D:
	if not root:
		return null
	var skels := _find_all_skeletons(root)
	for s in skels:
		if s.find_bone("DEF-spine.006") != -1:
			return s
		for b in range(s.get_bone_count()):
			if "head" in s.get_bone_name(b).to_lower():
				return s
	if skels.size() > 0:
		return skels[0]
	return null


func _find_anim_player(root: Node) -> AnimationPlayer:
	if not root:
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in _get_all_descendants(root):
		if child is AnimationPlayer:
			return child as AnimationPlayer
	return null


func _find_anim_tree(root: Node) -> AnimationTree:
	if not root:
		return null
	if root is AnimationTree:
		return root as AnimationTree
	for child in _get_all_descendants(root):
		if child is AnimationTree:
			return child as AnimationTree
	return null


func _find_all_skeletons(root: Node) -> Array[Skeleton3D]:
	var result: Array[Skeleton3D] = []
	if not root:
		return result
	if root is Skeleton3D:
		result.append(root as Skeleton3D)
	for child in _get_all_descendants(root):
		if child is Skeleton3D:
			result.append(child as Skeleton3D)
	return result

# ═══════════════════════════════════════════════════════════════════════════
#                BACKWARD-COMPATIBILITY HOOKS
# ═══════════════════════════════════════════════════════════════════════════

func spawn_kill_projectile(zombie_3d_pos: Vector3) -> void:
	if not kill_rect or not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.is_position_behind(zombie_3d_pos):
		return

	var screen_pos := camera.unproject_position(zombie_3d_pos)
	var proj := Label.new()
	proj.text = "+1"
	proj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	proj.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	proj.add_theme_font_size_override("font_size", 35)
	proj.add_theme_color_override("font_color", Color(0.2, 1.0, 0.5))
	proj.add_theme_color_override("font_outline_color", Color.BLACK)
	proj.add_theme_constant_override("outline_size", 6)
	if _font_sub:
		proj.add_theme_font_override("font", _font_sub)

	add_child(proj)
	proj.global_position = screen_pos - Vector2(22, 18)
	proj.scale = Vector2.ZERO

	var target_pos := kill_rect.global_position + kill_rect.size * 0.5 - Vector2(22, 18)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(proj, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var fly_tween := create_tween()
	fly_tween.tween_interval(0.25)
	fly_tween.tween_property(proj, "global_position", target_pos, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	fly_tween.finished.connect(func():
		proj.queue_free()
		if is_instance_valid(kill_rect):
			var bounce_tween := create_tween()
			bounce_tween.tween_property(kill_rect, "scale", Vector2(1.2, 1.2), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			bounce_tween.tween_property(kill_rect, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	)


func spawn_takedown_shockwave(_zombie_3d_pos: Vector3, _custom_scale: float = 1.0) -> void:
	pass


func spawn_defeat_shockwave(_zombie_3d_pos: Vector3) -> void:
	pass

# ═══════════════════════════════════════════════════════════════════════════
#                            HELPERS
# ═══════════════════════════════════════════════════════════════════════════

func _get_all_descendants(node: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child in node.get_children():
		result.append(child)
		result.append_array(_get_all_descendants(child))
	return result


func _assign_owners(root: Node) -> void:
	## Assign `root` as the owner of every descendant so that
	## scene-unique-name references like %OriginalSkeleton resolve correctly
	## inside AnimationPlayer track paths after a duplicate() call.
	for node in _get_all_descendants(root):
		node.owner = root
