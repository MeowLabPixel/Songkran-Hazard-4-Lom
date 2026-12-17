class_name PauseMenu
extends CanvasLayer

signal game_paused
signal game_resumed

var font_bold: Font = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")
var font_regular: Font = preload("res://scenes/font/iannnnn-DOG-Regular.ttf")
var font_vcd_bold: Font = preload("res://scenes/font/iannnnnVCD 2007 Bold.ttf")
const StyleBoxFancyScript = preload("res://addons/StyleboxFancy/StyleBoxFancy.gd")
const InteractionPromptBadgeScript = preload("res://scripts/ui/interaction_prompt_badge.gd")
const WaterEdgeAAShader: Shader = preload("res://shaders/water_edge_aa.gdshader")

const COLOR_DEEP_NAVY := Color(0.098, 0.086, 0.455, 1.0) # #191674
const COLOR_SHADOW_NAVY := Color(0.0, 0.087, 0.316, 1.0) # #001651
const COLOR_CARD_SHADOW := Color(0.063, 0.190, 0.368, 1.0)
const COLOR_CARD_CORAL := Color(1.0, 0.428, 0.433, 1.0)
const COLOR_BORDER_YELLOW := Color(0.987, 0.831, 0.13, 1.0)
const COLOR_ACCENT_YELLOW := Color(1.0, 0.88, 0.35, 1.0)
const COLOR_MINT_GREEN := Color(0.3, 0.95, 0.65, 1.0)
const COLOR_WATER_CYAN := Color(0.353, 0.761, 1.0, 1.0)
const COLOR_WARM_ORANGE := Color(1.0, 0.651, 0.216, 1.0)
const COLOR_CORAL_RED := Color(0.95, 0.35, 0.38, 1.0)

@export_group("UI Nodes")
@export var root_control: Control
@export var blur_rect: ColorRect
@export var water_rect: ColorRect
@export var dim_rect: ColorRect
@export var container_bg: Control
@export var center_container: CenterContainer
@export var card_panel: PanelContainer
@export var title_lbl: Label
@export var diff_badge: PanelContainer
@export var diff_lbl: Label
@export var resume_btn: Button
@export var load_save_btn: Button
@export var tutorials_btn: Button
@export var options_btn: Button
@export var quit_btn: Button
@export var bottom_info_box: Control
@export var description_lbl: Label
@export var select_guide_lbl: Label
@export var close_guide_lbl: Label
@export var guides_lbl: Label
@export var confirm_overlay: Control
@export var confirm_card: PanelContainer
@export var confirm_title_lbl: Label
@export var confirm_msg_lbl: Label
@export var confirm_yes_btn: Button
@export var confirm_no_btn: Button

@export_group("Style & Animation")
@export var blur_lod: float = 2.0
@export var hover_scale: float = 1.05
@export var expert_badge_color: Color = COLOR_WARM_ORANGE
@export var casual_badge_color: Color = COLOR_ACCENT_YELLOW
@export var font_title_en: Font = preload("res://scenes/font/iannnnnVCD 2007 Bold.ttf")
@export var font_title_th: Font = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")
@export var font_footer_en: Font = preload("res://scenes/font/iannnnnVCD 2007 Bold.ttf")
@export var font_footer_th: Font = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")

@export_group("Water Transition")
@export var animate_water_on_pause: bool = true
@export var water_fade_in_duration: float = 0.68
@export var water_fade_out_duration: float = 0.22
@export var water_pitch_from: float = 35.0
@export var water_pitch_to: float = -4.0
@export var water_cam_y_from: float = 5.0
@export var water_cam_y_to: float = 0.0
@export var water_surface_height_from: float = 0.5
@export var water_surface_height_to: float = 3.0
@export var water_dive_overshoot: float = 0.35
@export var water_pitch_overshoot: float = 2.5
@export var water_dive_fov_from: float = 0.82
@export var water_dive_splash_strength: float = 1.0
@export_range(0.1, 6.0, 0.05) var water_bubble_rise_speed: float = 1.0
@export_range(1.0, 6.0, 0.1) var water_dive_bubble_boost: float = 2.2
@export_range(0.0, 5.0, 0.01) var water_dive_bubble_hold_duration: float = 0.6
@export var water_idle_buoyancy: bool = true
@export_range(0.25, 1.0, 0.05) var water_resolution_scale: float = 0.5:
	set(val):
		water_resolution_scale = clampf(val, 0.25, 1.0)
		if is_node_ready():
			_ensure_water_subviewport_if_needed()
@export var water_edge_aa_enabled: bool = true:
	set(val):
		water_edge_aa_enabled = val
		if is_node_ready():
			_ensure_water_subviewport_if_needed()
			_apply_water_display_material()
@export_range(0.0, 1.0, 0.05) var water_edge_aa_strength: float = 0.8:
	set(val):
		water_edge_aa_strength = clampf(val, 0.0, 1.0)
		if _water_aa_mat and is_instance_valid(_water_aa_mat):
			_water_aa_mat.set_shader_parameter("edge_aa_strength", water_edge_aa_strength)
@export_range(0.0, 1.0, 0.05) var water_despeckle_strength: float = 0.5:
	set(val):
		water_despeckle_strength = clampf(val, 0.0, 1.0)
		if _water_aa_mat and is_instance_valid(_water_aa_mat):
			_water_aa_mat.set_shader_parameter("despeckle_strength", water_despeckle_strength)

@export_group("UI Fade")
@export var fade_other_ui_on_pause: bool = true
@export var other_ui_fade_out_duration: float = 0.16
@export var other_ui_fade_in_duration: float = 0.24

@export_group("Slide Transition")
@export var slide_from_below: bool = true
@export_range(0.1, 1.5, 0.02) var slide_in_duration: float = 0.44
@export_range(0.1, 1.0, 0.02) var slide_out_duration: float = 0.26
@export_range(0.05, 0.8, 0.02) var slide_overlay_fade_duration: float = 0.22
@export_range(0.05, 0.8, 0.02) var slide_ui_fade_in_duration: float = 0.24
@export_range(0.05, 0.5, 0.02) var slide_ui_fade_out_duration: float = 0.14
@export_range(0.1, 1.5, 0.05) var slide_distance_ratio: float = 1.0
@export var slide_wave_edge_enabled: bool = true
@export_range(0.0, 1.0, 0.01) var slide_wave_edge_hardness: float = 0.6

var _is_open: bool = false
var _is_transitioning: bool = false
var _is_confirm_open: bool = false
var _hovered_key: String = "resume"
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _menu_tween: Tween = null
var _water_tween: Tween = null
var _ui_fade_tween: Tween = null
var _confirm_tween: Tween = null
var _built_fallback: bool = false
var _paused_particles: Array[Dictionary] = []
var _faded_ui_items: Array[Dictionary] = []
var _external_pause_owner: Node = null
var _external_unpaused_nodes: Array[Dictionary] = []
var _external_paused_audio: bool = false

# Cached baseline water shader params from Inspector
var _water_params_cached: bool = false
var _base_water_opacity: float = 1.0
var _base_water_cam_pos: Vector3 = Vector3(0.0, 0.0, 2.0)
var _base_water_fov_zoom: float = 1.0
var _base_water_camera_roll: float = 0.0
var _base_water_bubble_speed: float = 1.0
var _base_water_bubble_distortion: float = 1.0
var _base_water_bubble_highlight: float = 0.0
var _water_buoyancy_active: bool = false
var _buoyancy_time: float = 0.0
var _bubble_time: float = 0.0
var _dive_bubble_speed_mult: float = 1.0
var _dive_bubbles_stopping: bool = false
var _dive_stop_bubble_time: float = -1.0
var _dive_cleanup_bubble_time: float = -1.0
var _visual_base_cached: bool = false
var _base_dim_alpha: float = 1.0
var _base_container_alpha: float = 1.0
var _base_card_alpha: float = 1.0
var _base_diff_alpha: float = 1.0
var _base_bottom_info_alpha: float = 1.0
var _water_mat: ShaderMaterial = null
var _blur_mat: ShaderMaterial = null
var _water_viewport: SubViewport = null
var _water_display: TextureRect = null
var _water_aa_mat: ShaderMaterial = null
var _water_premult_mat: CanvasItemMaterial = null

func _ready() -> void:
	if process_mode == Node.PROCESS_MODE_INHERIT:
		process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	add_to_group("pause_menu")
	var tree := get_tree()
	if tree and tree.root.has_node("GameManager"):
		tree.root.get_node("GameManager").pause_menu = self
	_bind_or_build_ui()
	_cache_water_base_params()
	_setup_water_subviewport()
	if get_viewport() and not get_viewport().size_changed.is_connected(_on_viewport_size_changed):
		get_viewport().size_changed.connect(_on_viewport_size_changed)

func _process(delta: float) -> void:
	if not visible or not _is_open:
		return
	var mat := _get_water_shader_material()
	if not mat:
		return

	# Integrate bubble time monotonically so rise speed boosts never jump or reverse bubbles
	_bubble_time += delta * maxf(water_bubble_rise_speed, 0.0) * _dive_bubble_speed_mult
	mat.set_shader_parameter("bubble_time_override", _bubble_time)

	# Disable extra dive swarm layers cleanly once all pre-stop active bubbles finish fading out
	if _dive_bubbles_stopping and _bubble_time >= _dive_cleanup_bubble_time:
		_dive_bubbles_stopping = false
		mat.set_shader_parameter("dive_bubble_amount", 0.0)
		mat.set_shader_parameter("dive_bubble_stop_time", -1.0)

	if not _water_buoyancy_active or not water_idle_buoyancy:
		return
	_buoyancy_time += delta
	var ramp := minf(_buoyancy_time / 0.8, 1.0)
	var blend := ramp * ramp * (3.0 - 2.0 * ramp)
	var bob_y := sin(_buoyancy_time * 1.15) * 0.08 * blend
	var sway_roll := sin(_buoyancy_time * 0.72) * 0.85 * blend
	var sway_pitch := sin(_buoyancy_time * 0.9) * 0.55 * blend
	mat.set_shader_parameter("camera_position", Vector3(_base_water_cam_pos.x, water_cam_y_to + bob_y, _base_water_cam_pos.z))
	mat.set_shader_parameter("camera_roll", _base_water_camera_roll + sway_roll)
	mat.set_shader_parameter("camera_pitch", water_pitch_to + sway_pitch)

func _exit_tree() -> void:
	_restore_external_unpaused_nodes()
	_external_pause_owner = null
	_set_world_particles_paused(false)
	_restore_other_ui_immediate()
	var tree := get_tree()
	if tree:
		if (_is_open or _external_paused_audio) and tree.paused:
			tree.paused = false
			if typeof(SoundManager) != TYPE_NIL and SoundManager.has_method("set_gameplay_paused"):
				SoundManager.set_gameplay_paused(false)
		_external_paused_audio = false
		if tree.root.has_node("GameManager"):
			var gm = tree.root.get_node("GameManager")
			if gm.get("pause_menu") == self:
				gm.pause_menu = null

func is_pause_menu_open() -> bool:
	return _is_open

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
	var key_event := event as InputEventKey
	if not _is_open:
		if key_event.keycode == KEY_ESCAPE and _can_pause():
			get_viewport().set_input_as_handled()
			pause_game()
		return

	if _is_transitioning:
		if key_event.keycode in [KEY_ESCAPE, KEY_Q, KEY_E]:
			get_viewport().set_input_as_handled()
		return

	if key_event.keycode in [KEY_ESCAPE, KEY_Q]:
		get_viewport().set_input_as_handled()
		if _is_confirm_open:
			_close_quit_confirm()
		else:
			resume_game()
	elif key_event.keycode == KEY_E:
		get_viewport().set_input_as_handled()
		var focused := get_viewport().gui_get_focus_owner()
		if focused is Button and not focused.disabled:
			focused.emit_signal("pressed")
	elif key_event.keycode in [KEY_W, KEY_UP]:
		if not _is_confirm_open:
			get_viewport().set_input_as_handled()
			_move_menu_focus(-1)
	elif key_event.keycode in [KEY_S, KEY_DOWN]:
		if not _is_confirm_open:
			get_viewport().set_input_as_handled()
			_move_menu_focus(1)
	elif key_event.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
		if _is_confirm_open:
			get_viewport().set_input_as_handled()
			_toggle_confirm_focus()

func _can_pause() -> bool:
	if _is_transitioning or (_external_pause_owner != null and is_instance_valid(_external_pause_owner)):
		return false

	var tree := get_tree()
	if not tree or not tree.current_scene:
		return false

	# Do not pause if loading screen is still active in root
	for child in tree.root.get_children():
		if child.name.to_lower().contains("loading"):
			return false

	# Block pausing once a game run has ended (victory/defeat result screens)
	if tree.root.has_node("GameManager"):
		var gm = tree.root.get_node("GameManager")
		if gm.is_game_ended:
			return false

	# Check Player state if a Player exists in this scene (alive & not in Merchant Shop)
	var player = tree.get_first_node_in_group("player")
	if player and is_instance_valid(player):
		if player.has_method("is_dead") and player.is_dead():
			return false
		if player.get("is_in_shop") == true:
			return false

	# Check if any MerchantShopMenu is open or transitioning
	var shop_menu = tree.current_scene.find_child("MerchantShopMenu", true, false)
	if shop_menu:
		if shop_menu.has_method("is_shop_open") and shop_menu.is_shop_open():
			return false
		if shop_menu.get("_is_transitioning") == true:
			return false

	# Check Follower (Anchalee) alive state if present
	var follower = tree.get_first_node_in_group("Anchalee")
	if follower and is_instance_valid(follower) and follower.get("is_dead") == true:
		return false

	return true

func pause_game() -> void:
	if _is_open or _is_transitioning:
		return

	var tree := get_tree()
	if not tree:
		return

	_is_open = true
	_is_transitioning = true
	_is_confirm_open = false
	_hovered_key = "resume"
	_previous_mouse_mode = Input.get_mouse_mode()

	if confirm_overlay:
		confirm_overlay.visible = false
	_refresh_texts_and_difficulty()

	tree.paused = true
	_prepare_world_for_pause()
	_fade_out_other_ui(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if typeof(SoundManager) != TYPE_NIL:
		if SoundManager.has_method("set_gameplay_paused"):
			SoundManager.set_gameplay_paused(true)
		SoundManager.play_2d("Hover_Ui")

	_cache_water_base_params()
	_sync_edge_hardness()
	_set_water_viewport_active(true)
	visible = true
	set_process(true)
	if card_panel:
		card_panel.pivot_offset = card_panel.size * 0.5

	if _menu_tween and _menu_tween.is_valid():
		_menu_tween.kill()

	_menu_tween = create_tween().set_parallel(true)

	if slide_from_below:
		var in_dur := maxf(slide_in_duration, 0.12)
		var overlay_fade_dur := maxf(slide_overlay_fade_duration, 0.05)
		var ui_in_dur := maxf(slide_ui_fade_in_duration, 0.05)
		var ui_in_delay := in_dur * 0.65
		var start_y := _get_slide_distance()
		var edge_start := 1.0 if slide_wave_edge_enabled else 0.0
		offset = Vector2(0.0, start_y)
		if root_control:
			root_control.modulate.a = 1.0
		_set_rise_edge_wave(edge_start)
		if dim_rect:
			dim_rect.modulate.a = 0.0
			_menu_tween.tween_property(dim_rect, "modulate:a", _base_dim_alpha, overlay_fade_dur).set_delay(in_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if container_bg:
			container_bg.modulate.a = 0.0
			_menu_tween.tween_property(container_bg, "modulate:a", _base_container_alpha, overlay_fade_dur).set_delay(in_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		for entry in _get_foreground_ui_entries():
			var node: Control = entry["node"]
			var target_a: float = float(entry["alpha"])
			var extra_delay: float = float(entry["delay"])
			node.modulate.a = 0.0
			_menu_tween.tween_property(node, "modulate:a", target_a, ui_in_dur).set_delay(ui_in_delay + extra_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_menu_tween.tween_property(self, "offset:y", 0.0, in_dur).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		if slide_wave_edge_enabled:
			_menu_tween.tween_method(_set_rise_edge_wave, edge_start, 0.0, in_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		if card_panel:
			card_panel.scale = Vector2(0.92, 0.92)
			_menu_tween.tween_property(card_panel, "scale", Vector2.ONE, maxf(in_dur * 0.85, ui_in_dur)).set_delay(minf(0.08, in_dur * 0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		offset = Vector2.ZERO
		_set_rise_edge_wave(0.0)
		var ui_in_dur := maxf(slide_ui_fade_in_duration, 0.05)
		if root_control:
			root_control.modulate.a = 0.0
			_menu_tween.tween_property(root_control, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		for entry in _get_foreground_ui_entries():
			var node: Control = entry["node"]
			node.modulate.a = 0.0
			_menu_tween.tween_property(node, "modulate:a", float(entry["alpha"]), ui_in_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if card_panel:
			card_panel.scale = Vector2(0.86, 0.86)
			_menu_tween.tween_property(card_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var b_mat := _get_blur_shader_material()
	if b_mat:
		var blur_dur := maxf(slide_in_duration * 0.8, 0.2) if slide_from_below else 0.2
		b_mat.set_shader_parameter("lod", 0.0)
		_menu_tween.tween_method(
			func(val: float): b_mat.set_shader_parameter("lod", val),
			0.0,
			blur_lod,
			blur_dur
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if b_mat.get_shader_parameter("effect_strength") != null:
			b_mat.set_shader_parameter("effect_strength", 0.0)
			_menu_tween.tween_method(
				func(val: float): b_mat.set_shader_parameter("effect_strength", val),
				0.0,
				1.0,
				maxf(slide_in_duration * 0.65, 0.2) if slide_from_below else 0.24
			).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var ready_delay := maxf(slide_in_duration, 0.12) if slide_from_below else 0.24
	_menu_tween.tween_callback(func():
		_is_transitioning = false
		if resume_btn and is_instance_valid(resume_btn):
			resume_btn.grab_focus()
	).set_delay(ready_delay)

	_play_water_dive_in()
	game_paused.emit()

func resume_game() -> void:
	if not _is_open or _is_transitioning:
		return

	_is_transitioning = true
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Cancel_UI")

	if _menu_tween and _menu_tween.is_valid():
		_menu_tween.kill()

	if card_panel:
		card_panel.pivot_offset = card_panel.size * 0.5
	_sync_edge_hardness()

	_menu_tween = create_tween().set_parallel(true)
	var out_dur := maxf(slide_out_duration, 0.12) if slide_from_below else 0.14
	var pre_fade := minf(0.08, out_dur * 0.3) if slide_from_below else 0.0
	var ui_out_dur := maxf(slide_ui_fade_out_duration, 0.05)

	for entry in _get_foreground_ui_entries():
		var node: Control = entry["node"]
		_menu_tween.tween_property(node, "modulate:a", 0.0, ui_out_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if slide_from_below:
		var target_y := _get_slide_distance()
		var edge_end := 1.0 if slide_wave_edge_enabled else 0.0
		if dim_rect:
			_menu_tween.tween_property(dim_rect, "modulate:a", 0.0, pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if container_bg:
			_menu_tween.tween_property(container_bg, "modulate:a", 0.0, pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_menu_tween.tween_property(self, "offset:y", target_y, out_dur).set_delay(pre_fade).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		if slide_wave_edge_enabled:
			_menu_tween.tween_method(_set_rise_edge_wave, 0.0, edge_end, out_dur * 0.4).set_delay(pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if card_panel:
			_menu_tween.tween_property(card_panel, "scale", Vector2(0.92, 0.92), out_dur).set_delay(pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		if root_control:
			_menu_tween.tween_property(root_control, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if card_panel:
			_menu_tween.tween_property(card_panel, "scale", Vector2(0.88, 0.88), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	var b_mat := _get_blur_shader_material()
	if b_mat:
		var start_lod = b_mat.get_shader_parameter("lod")
		if start_lod == null:
			start_lod = blur_lod
		_menu_tween.tween_method(
			func(val: float): b_mat.set_shader_parameter("lod", val),
			float(start_lod),
			0.0,
			out_dur
		).set_delay(pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		var start_eff = b_mat.get_shader_parameter("effect_strength")
		if start_eff != null:
			_menu_tween.tween_method(
				func(val: float): b_mat.set_shader_parameter("effect_strength", val),
				float(start_eff),
				0.0,
				out_dur
			).set_delay(pre_fade).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	_play_water_surface_out(pre_fade)

	_menu_tween.chain().tween_callback(func():
		_complete_resume()
	)

func _complete_resume() -> void:
	if _water_tween and _water_tween.is_valid():
		_water_tween.kill()
		_water_tween = null
	if _confirm_tween and _confirm_tween.is_valid():
		_confirm_tween.kill()
		_confirm_tween = null
	_water_buoyancy_active = false
	_is_confirm_open = false
	if confirm_overlay:
		confirm_overlay.visible = false
	_restore_water_base_params()
	_restore_slide_state()
	_set_world_particles_paused(false)
	_set_water_viewport_active(false)
	set_process(false)

	_is_open = false
	_is_transitioning = false
	visible = false

	var tree := get_tree()
	if tree:
		tree.paused = false

	_fade_in_other_ui()

	if typeof(SoundManager) != TYPE_NIL and SoundManager.has_method("set_gameplay_paused"):
		SoundManager.set_gameplay_paused(false)

	var has_player := false
	if tree:
		var player = tree.get_first_node_in_group("player")
		has_player = player != null and is_instance_valid(player)

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if has_player else _previous_mouse_mode)
	_sync_player_inputs_after_resume()
	game_resumed.emit()

func force_close() -> void:
	if _menu_tween and _menu_tween.is_valid():
		_menu_tween.kill()
		_menu_tween = null
	if _water_tween and _water_tween.is_valid():
		_water_tween.kill()
		_water_tween = null
	if _confirm_tween and _confirm_tween.is_valid():
		_confirm_tween.kill()
		_confirm_tween = null
	_water_buoyancy_active = false
	_is_confirm_open = false
	if confirm_overlay:
		confirm_overlay.visible = false
	_restore_water_base_params()
	_restore_slide_state()
	_restore_external_unpaused_nodes()
	_external_pause_owner = null
	_external_paused_audio = false
	_set_world_particles_paused(false)
	_restore_other_ui_immediate()
	_set_water_viewport_active(false)
	set_process(false)
	_is_open = false
	_is_transitioning = false
	visible = false
	var tree := get_tree()
	if tree and tree.paused:
		tree.paused = false
	if typeof(SoundManager) != TYPE_NIL and SoundManager.has_method("set_gameplay_paused"):
		SoundManager.set_gameplay_paused(false)

func begin_external_pause_overlay(owner_ui: Node, unpaused_nodes: Array[Node] = [], pause_audio: bool = true) -> void:
	if _is_open or not is_instance_valid(owner_ui):
		return
	var tree := get_tree()
	if not tree:
		return

	if _ui_fade_tween and _ui_fade_tween.is_valid():
		_restore_other_ui_immediate()

	_restore_external_unpaused_nodes()
	_external_pause_owner = owner_ui
	_external_paused_audio = false

	for target in unpaused_nodes:
		if is_instance_valid(target):
			_external_unpaused_nodes.append({
				"node": target,
				"process_mode": target.process_mode
			})
			target.process_mode = Node.PROCESS_MODE_ALWAYS

	tree.paused = true
	_prepare_world_for_pause(owner_ui)
	_fade_out_other_ui(true)

	if pause_audio and typeof(SoundManager) != TYPE_NIL and SoundManager.has_method("set_gameplay_paused"):
		SoundManager.set_gameplay_paused(true)
		_external_paused_audio = true

func end_external_pause_overlay(owner_ui: Node) -> void:
	if _external_pause_owner != null and owner_ui != _external_pause_owner:
		return

	_restore_external_unpaused_nodes()
	_external_pause_owner = null
	_set_world_particles_paused(false)

	var tree := get_tree()
	if tree and not _is_open:
		tree.paused = false

	_fade_in_other_ui()

	if _external_paused_audio and typeof(SoundManager) != TYPE_NIL and SoundManager.has_method("set_gameplay_paused"):
		SoundManager.set_gameplay_paused(false)
	_external_paused_audio = false
	_sync_player_inputs_after_resume()

func _restore_external_unpaused_nodes() -> void:
	for entry in _external_unpaused_nodes:
		var node := entry.get("node") as Node
		if is_instance_valid(node):
			node.process_mode = entry.get("process_mode", Node.PROCESS_MODE_INHERIT) as Node.ProcessMode
	_external_unpaused_nodes.clear()

func _is_node_in_subtree(node: Node, root: Node) -> bool:
	return root != null and is_instance_valid(root) and (node == root or root.is_ancestor_of(node))

func _prepare_world_for_pause(excluded_ui: Node = null) -> void:
	_paused_particles.clear()
	var collect_ui := fade_other_ui_on_pause and _faded_ui_items.is_empty()
	var seen_ui := {}
	var tree := get_tree()
	if not tree or not tree.current_scene:
		return

	var scene_root := tree.current_scene
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == self or is_ancestor_of(node):
			continue
		if _is_node_in_subtree(node, excluded_ui):
			continue
		if node is GPUParticles3D or node is CPUParticles3D or node is GPUParticles2D or node is CPUParticles2D:
			if node.process_mode != Node.PROCESS_MODE_ALWAYS:
				var cur_scale: float = float(node.get("speed_scale"))
				if cur_scale != 0.0:
					_paused_particles.append({"node": node, "speed_scale": cur_scale})
					node.set("speed_scale", 0.0)
		var check_ui_children := collect_ui and (node is CanvasLayer or (node == scene_root and scene_root is Control))
		for child in node.get_children():
			if check_ui_children and child != self and not is_ancestor_of(child) and not _is_node_in_subtree(child, excluded_ui):
				if child is CanvasItem and child.visible and not seen_ui.has(child):
					seen_ui[child] = true
					_faded_ui_items.append({"node": child, "alpha": child.modulate.a})
			stack.append(child)

func _set_world_particles_paused(paused: bool) -> void:
	if not paused:
		for entry in _paused_particles:
			var p = entry.get("node")
			if is_instance_valid(p):
				p.set("speed_scale", entry.get("speed_scale", 1.0))
		_paused_particles.clear()
		return
	_prepare_world_for_pause()

func _collect_other_ui_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var tree := get_tree()
	if not tree or not tree.current_scene:
		return items

	var scene_root := tree.current_scene
	var seen := {}
	var stack: Array[Node] = [scene_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == self or is_ancestor_of(node):
			continue
		if node is CanvasLayer or (node == scene_root and scene_root is Control):
			for child in node.get_children():
				if child == self or is_ancestor_of(child):
					continue
				if child is CanvasItem:
					if child.visible and not seen.has(child):
						seen[child] = true
						items.append({"node": child, "alpha": child.modulate.a})
				elif child is CanvasLayer:
					stack.append(child)
			continue
		for child in node.get_children():
			stack.append(child)
	return items

func _fade_out_other_ui(skip_collect: bool = false) -> void:
	if not fade_other_ui_on_pause:
		return
	if _ui_fade_tween and _ui_fade_tween.is_valid():
		_ui_fade_tween.kill()
		_ui_fade_tween = null

	if not skip_collect and _faded_ui_items.is_empty():
		_faded_ui_items = _collect_other_ui_items()

	if _faded_ui_items.is_empty():
		return

	var dur := maxf(other_ui_fade_out_duration, 0.05)
	_ui_fade_tween = create_tween().set_parallel(true)
	for entry in _faded_ui_items:
		var item = entry.get("node")
		if is_instance_valid(item) and item is CanvasItem:
			_ui_fade_tween.tween_property(item, "modulate:a", 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _fade_in_other_ui() -> void:
	if _ui_fade_tween and _ui_fade_tween.is_valid():
		_ui_fade_tween.kill()
		_ui_fade_tween = null
	if _faded_ui_items.is_empty():
		return

	var dur := maxf(other_ui_fade_in_duration, 0.05)
	_ui_fade_tween = create_tween().set_parallel(true)
	for entry in _faded_ui_items:
		var item = entry.get("node")
		var orig_alpha: float = float(entry.get("alpha", 1.0))
		if is_instance_valid(item) and item is CanvasItem:
			_ui_fade_tween.tween_property(item, "modulate:a", orig_alpha, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_ui_fade_tween.chain().tween_callback(func():
		_faded_ui_items.clear()
	)

func _restore_other_ui_immediate() -> void:
	if _ui_fade_tween and _ui_fade_tween.is_valid():
		_ui_fade_tween.kill()
		_ui_fade_tween = null
	for entry in _faded_ui_items:
		var item = entry.get("node")
		var orig_alpha: float = float(entry.get("alpha", 1.0))
		if is_instance_valid(item) and item is CanvasItem:
			item.modulate.a = orig_alpha
	_faded_ui_items.clear()

func _get_blur_shader_material() -> ShaderMaterial:
	if _blur_mat and is_instance_valid(_blur_mat):
		return _blur_mat
	if blur_rect and blur_rect.material is ShaderMaterial:
		_blur_mat = blur_rect.material as ShaderMaterial
		return _blur_mat
	return null

func _get_water_shader_material() -> ShaderMaterial:
	if _water_mat and is_instance_valid(_water_mat):
		return _water_mat
	if water_rect and water_rect.material is ShaderMaterial:
		_water_mat = water_rect.material as ShaderMaterial
		return _water_mat
	return null

func _get_shader_float(mat: ShaderMaterial, param: String, fallback: float) -> float:
	var val = mat.get_shader_parameter(param)
	return fallback if val == null else float(val)

func _get_slide_distance() -> float:
	var vp_h := 720.0
	if root_control and root_control.size.y > 10.0:
		vp_h = root_control.size.y
	elif get_viewport():
		var vis_h := get_viewport().get_visible_rect().size.y
		if vis_h > 10.0:
			vp_h = vis_h
	return vp_h * maxf(slide_distance_ratio, 0.0)

func _sync_edge_hardness() -> void:
	var b_mat := _get_blur_shader_material()
	if b_mat:
		b_mat.set_shader_parameter("edge_hardness", slide_wave_edge_hardness)
	var w_mat := _get_water_shader_material()
	if w_mat:
		w_mat.set_shader_parameter("edge_hardness", slide_wave_edge_hardness)

func _set_rise_edge_wave(val: float) -> void:
	var b_mat := _get_blur_shader_material()
	if b_mat:
		b_mat.set_shader_parameter("rise_edge_wave", val)
	var w_mat := _get_water_shader_material()
	if w_mat:
		w_mat.set_shader_parameter("rise_edge_wave", val)

func _get_foreground_ui_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if card_panel and is_instance_valid(card_panel):
		entries.append({ "node": card_panel, "alpha": _base_card_alpha, "delay": 0.0 })
	if diff_badge and is_instance_valid(diff_badge):
		entries.append({ "node": diff_badge, "alpha": _base_diff_alpha, "delay": 0.04 })
	if bottom_info_box and is_instance_valid(bottom_info_box):
		entries.append({ "node": bottom_info_box, "alpha": _base_bottom_info_alpha, "delay": 0.04 })
	return entries

func _restore_slide_state() -> void:
	offset = Vector2.ZERO
	_set_rise_edge_wave(0.0)
	if _visual_base_cached:
		if dim_rect:
			dim_rect.modulate.a = _base_dim_alpha
		if container_bg:
			container_bg.modulate.a = _base_container_alpha
		for entry in _get_foreground_ui_entries():
			var node: Control = entry["node"]
			node.modulate.a = float(entry["alpha"])

func _cache_water_base_params() -> void:
	if not _visual_base_cached:
		_visual_base_cached = true
		if dim_rect:
			_base_dim_alpha = dim_rect.modulate.a
		if container_bg:
			_base_container_alpha = container_bg.modulate.a
		if card_panel:
			_base_card_alpha = card_panel.modulate.a
		if diff_badge:
			_base_diff_alpha = diff_badge.modulate.a
		if bottom_info_box:
			_base_bottom_info_alpha = bottom_info_box.modulate.a
		if blur_rect and blur_rect.material is ShaderMaterial:
			_blur_mat = (blur_rect.material as ShaderMaterial).duplicate() as ShaderMaterial
			blur_rect.material = _blur_mat

	if _water_params_cached:
		return
	var mat := _get_water_shader_material()
	if not mat:
		return
	# Duplicate once so runtime animation never mutates a shared resource
	mat = mat.duplicate() as ShaderMaterial
	water_rect.material = mat
	_water_mat = mat
	_water_params_cached = true

	_base_water_opacity = _get_shader_float(mat, "opacity", 1.0)
	var cam_pos = mat.get_shader_parameter("camera_position")
	_base_water_cam_pos = cam_pos if cam_pos is Vector3 else Vector3(0.0, 0.0, 2.0)
	_base_water_fov_zoom = _get_shader_float(mat, "fov_zoom", 1.0)
	_base_water_camera_roll = _get_shader_float(mat, "camera_roll", 0.0)
	_base_water_bubble_speed = _get_shader_float(mat, "bubble_speed", 1.0)
	_base_water_bubble_distortion = _get_shader_float(mat, "bubble_distortion", 1.0)
	_base_water_bubble_highlight = _get_shader_float(mat, "bubble_highlight", 0.0)

func _compute_water_viewport_size() -> Vector2i:
	var base_size := Vector2(1280.0, 720.0)
	if root_control and root_control.size.x > 10.0 and root_control.size.y > 10.0:
		base_size = root_control.size
	elif get_viewport():
		var vis_size := get_viewport().get_visible_rect().size
		if vis_size.x > 10.0 and vis_size.y > 10.0:
			base_size = vis_size
	var scale := clampf(water_resolution_scale, 0.25, 1.0)
	return Vector2i(maxi(64, int(round(base_size.x * scale))), maxi(64, int(round(base_size.y * scale))))

func _update_water_subviewport_size() -> void:
	if not _water_viewport or not is_instance_valid(_water_viewport):
		return
	var target_size := _compute_water_viewport_size()
	if _water_viewport.size != target_size:
		_water_viewport.size = target_size

func _ensure_water_subviewport_if_needed() -> void:
	if (water_resolution_scale < 0.99 or water_edge_aa_enabled) and _water_viewport == null:
		_setup_water_subviewport()
		if _is_open:
			_set_water_viewport_active(true)
	elif _water_viewport and is_instance_valid(_water_viewport):
		_update_water_subviewport_size()

func _apply_water_display_material() -> void:
	if not _water_display or not is_instance_valid(_water_display):
		return
	if water_edge_aa_enabled and WaterEdgeAAShader:
		if not _water_aa_mat or not is_instance_valid(_water_aa_mat):
			_water_aa_mat = ShaderMaterial.new()
			_water_aa_mat.shader = WaterEdgeAAShader
		_water_aa_mat.set_shader_parameter("edge_aa_strength", water_edge_aa_strength)
		_water_aa_mat.set_shader_parameter("despeckle_strength", water_despeckle_strength)
		_water_display.material = _water_aa_mat
	else:
		if not _water_premult_mat or not is_instance_valid(_water_premult_mat):
			_water_premult_mat = CanvasItemMaterial.new()
			_water_premult_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		_water_display.material = _water_premult_mat

func _setup_water_subviewport() -> void:
	if (water_resolution_scale >= 0.99 and not water_edge_aa_enabled) or _water_viewport != null:
		return
	if not water_rect or not is_instance_valid(water_rect) or not root_control:
		return
	var water_parent := water_rect.get_parent()
	if not water_parent:
		return
	var insert_idx := water_rect.get_index()

	_water_viewport = SubViewport.new()
	_water_viewport.name = "WaterViewport"
	_water_viewport.transparent_bg = true
	_water_viewport.disable_3d = true
	_water_viewport.gui_disable_input = true
	_water_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_water_viewport.size = _compute_water_viewport_size()
	add_child(_water_viewport)

	water_parent.remove_child(water_rect)
	_water_viewport.add_child(water_rect)
	water_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_water_display = TextureRect.new()
	_water_display.name = "WaterDisplay"
	_water_display.texture = _water_viewport.get_texture()
	_water_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_water_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_water_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_water_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_water_display.stretch_mode = TextureRect.STRETCH_SCALE
	_apply_water_display_material()
	water_parent.add_child(_water_display)
	water_parent.move_child(_water_display, insert_idx)

func _set_water_viewport_active(active: bool) -> void:
	if not _water_viewport or not is_instance_valid(_water_viewport):
		return
	if active:
		_update_water_subviewport_size()
		_water_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_water_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _on_viewport_size_changed() -> void:
	_update_water_subviewport_size()

func _restore_water_base_params() -> void:
	_dive_bubble_speed_mult = 1.0
	_dive_bubbles_stopping = false
	_dive_stop_bubble_time = -1.0
	_dive_cleanup_bubble_time = -1.0
	if not _water_params_cached:
		return
	var mat := _get_water_shader_material()
	if not mat:
		return
	mat.set_shader_parameter("opacity", _base_water_opacity)
	mat.set_shader_parameter("camera_position", Vector3(_base_water_cam_pos.x, water_cam_y_to, _base_water_cam_pos.z))
	mat.set_shader_parameter("camera_pitch", water_pitch_to)
	mat.set_shader_parameter("camera_roll", _base_water_camera_roll)
	mat.set_shader_parameter("surface_height", water_surface_height_to)
	mat.set_shader_parameter("fov_zoom", _base_water_fov_zoom)
	mat.set_shader_parameter("dive_splash", 0.0)
	mat.set_shader_parameter("rise_edge_wave", 0.0)
	mat.set_shader_parameter("dive_bubble_amount", 0.0)
	mat.set_shader_parameter("dive_bubble_stop_time", -1.0)
	mat.set_shader_parameter("bubble_time_override", -1.0)
	mat.set_shader_parameter("bubble_speed", _base_water_bubble_speed)
	mat.set_shader_parameter("bubble_distortion", _base_water_bubble_distortion)
	mat.set_shader_parameter("bubble_highlight", _base_water_bubble_highlight)

func _play_water_dive_in() -> void:
	if not animate_water_on_pause:
		return
	_cache_water_base_params()
	var mat := _get_water_shader_material()
	if not mat:
		return

	if _water_tween and _water_tween.is_valid():
		_water_tween.kill()
	_water_buoyancy_active = false
	_buoyancy_time = 0.0
	_bubble_time = Time.get_ticks_msec() * 0.001
	_dive_bubble_speed_mult = maxf(water_dive_bubble_boost, 1.0)
	_dive_bubbles_stopping = false
	_dive_stop_bubble_time = -1.0
	_dive_cleanup_bubble_time = -1.0

	var total_dur := maxf(water_fade_in_duration, 0.15)
	var plunge_dur := total_dur * 0.62
	var settle_dur := total_dur * 0.38
	var cam_x := _base_water_cam_pos.x
	var cam_z := _base_water_cam_pos.z

	var pitch_dip := water_pitch_to - water_pitch_overshoot
	var cam_y_dip := water_cam_y_to - water_dive_overshoot
	var surf_overshoot := water_surface_height_to + 0.25
	var start_fov := maxf(_base_water_fov_zoom * water_dive_fov_from, 0.2)
	var start_bubble_dist := clampf(_base_water_bubble_distortion * 1.6, 0.0, 3.0)
	var start_bubble_hl := clampf(_base_water_bubble_highlight + 0.35, 0.0, 2.0)

	# Set initial above-surface entry state
	mat.set_shader_parameter("opacity", 0.0)
	mat.set_shader_parameter("camera_pitch", water_pitch_from)
	mat.set_shader_parameter("camera_position", Vector3(cam_x, water_cam_y_from, cam_z))
	mat.set_shader_parameter("surface_height", water_surface_height_from)
	mat.set_shader_parameter("camera_roll", _base_water_camera_roll)
	mat.set_shader_parameter("fov_zoom", start_fov)
	mat.set_shader_parameter("dive_splash", 0.0)
	mat.set_shader_parameter("dive_bubble_amount", 0.0)
	mat.set_shader_parameter("dive_bubble_stop_time", -1.0)
	mat.set_shader_parameter("bubble_time_override", _bubble_time)
	mat.set_shader_parameter("bubble_speed", _base_water_bubble_speed)
	mat.set_shader_parameter("bubble_distortion", start_bubble_dist)
	mat.set_shader_parameter("bubble_highlight", start_bubble_hl)

	_water_tween = create_tween().set_parallel(true)

	# 1. Smooth alpha fade in (instant crest visibility when sliding up from below)
	var opacity_dur := 0.08 if slide_from_below else minf(0.24, plunge_dur)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("opacity", v),
		0.0,
		_base_water_opacity,
		opacity_dur
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Two-stage buoyant plunge -> settle for pitch, depth Y, and surface ceiling
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_pitch", v),
		water_pitch_from,
		pitch_dip,
		plunge_dur
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_pitch", v),
		pitch_dip,
		water_pitch_to,
		settle_dur
	).set_delay(plunge_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_position", Vector3(cam_x, v, cam_z)),
		water_cam_y_from,
		cam_y_dip,
		plunge_dur
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_position", Vector3(cam_x, v, cam_z)),
		cam_y_dip,
		water_cam_y_to,
		settle_dur
	).set_delay(plunge_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("surface_height", v),
		water_surface_height_from,
		surf_overshoot,
		plunge_dur
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("surface_height", v),
		surf_overshoot,
		water_surface_height_to,
		settle_dur
	).set_delay(plunge_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# 3. Wide-angle plunge zoom settle
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("fov_zoom", v),
		start_fov,
		_base_water_fov_zoom,
		total_dur
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	# 4. Lens breach ripple & foam (short burst) + decoupled bubble swarm that stays & fades naturally
	if water_dive_splash_strength > 0.001:
		var peak_t := minf(0.10, plunge_dur * 0.35)
		var decay_t := maxf(total_dur * 1.35 - peak_t, 0.75)
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("dive_splash", v),
			0.0,
			water_dive_splash_strength,
			peak_t
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("dive_splash", v),
			water_dive_splash_strength,
			0.0,
			decay_t
		).set_delay(peak_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		# Spawn dive swarm at full strength; keep it active cleanly past splash decay before per-column natural fade-out
		var swarm_strength := clampf(water_dive_splash_strength, 0.0, 1.0)
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("dive_bubble_amount", v),
			0.0,
			swarm_strength,
			peak_t
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		var hold_delay := peak_t + maxf(water_dive_bubble_hold_duration, 0.0)
		_water_tween.tween_callback(func():
			if not _is_open or not is_instance_valid(mat):
				return
			_dive_stop_bubble_time = _bubble_time
			mat.set_shader_parameter("dive_bubble_stop_time", _dive_stop_bubble_time)
			var t_spd := maxf(_get_shader_float(mat, "time_speed", 1.0), 0.1)
			var d_spd := maxf(_get_shader_float(mat, "dive_bubble_speed", 2.4), 0.1) * 0.9
			_dive_cleanup_bubble_time = _dive_stop_bubble_time + 1.40 / (t_spd * d_spd * 0.22) + 0.25
			_dive_bubbles_stopping = true
		).set_delay(hold_delay)

	# 5. Monotonic dive-in rise-speed boost -> smooth settle + highlight/distortion settle
	if water_dive_bubble_boost > 1.01:
		_water_tween.tween_method(
			func(v: float): _dive_bubble_speed_mult = v,
			water_dive_bubble_boost,
			1.0,
			maxf(total_dur * 1.4, 0.9)
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("bubble_distortion", v),
		start_bubble_dist,
		_base_water_bubble_distortion,
		total_dur
	).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("bubble_highlight", v),
		start_bubble_hl,
		_base_water_bubble_highlight,
		total_dur
	).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# Start idle buoyancy right when the plunge-settle completes (smoothly ramped from 0)
	_water_tween.tween_callback(func():
		_water_buoyancy_active = true
	).set_delay(total_dur)

func _play_water_surface_out(start_delay: float = 0.0) -> void:
	if not animate_water_on_pause:
		return
	var mat := _get_water_shader_material()
	if not mat:
		return

	if _water_tween and _water_tween.is_valid():
		_water_tween.kill()
	_water_buoyancy_active = false
	_dive_bubbles_stopping = false

	var out_dur := maxf(slide_out_duration, 0.12) if slide_from_below else maxf(water_fade_out_duration, 0.1)
	var cur_opacity := _get_shader_float(mat, "opacity", _base_water_opacity)
	var cur_pitch := _get_shader_float(mat, "camera_pitch", water_pitch_to)
	var cur_cam = mat.get_shader_parameter("camera_position")
	var cur_cam_vec: Vector3 = cur_cam if cur_cam is Vector3 else Vector3(_base_water_cam_pos.x, water_cam_y_to, _base_water_cam_pos.z)
	var cur_surf := _get_shader_float(mat, "surface_height", water_surface_height_to)
	var cur_splash := _get_shader_float(mat, "dive_splash", 0.0)
	var cur_dive_bubbles := _get_shader_float(mat, "dive_bubble_amount", 0.0)
	var cam_x := _base_water_cam_pos.x
	var cam_z := _base_water_cam_pos.z

	_water_tween = create_tween().set_parallel(true)
	if slide_from_below:
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("opacity", v),
			cur_opacity,
			0.0,
			out_dur * 0.3
		).set_delay(start_delay + out_dur * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	else:
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("opacity", v),
			cur_opacity,
			0.0,
			out_dur
		).set_delay(start_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_pitch", v),
		cur_pitch,
		water_pitch_from,
		out_dur
	).set_delay(start_delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("camera_position", Vector3(cam_x, v, cam_z)),
		cur_cam_vec.y,
		water_cam_y_from,
		out_dur
	).set_delay(start_delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_water_tween.tween_method(
		func(v: float): mat.set_shader_parameter("surface_height", v),
		cur_surf,
		water_surface_height_from,
		out_dur
	).set_delay(start_delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if cur_splash > 0.001:
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("dive_splash", v),
			cur_splash,
			0.0,
			out_dur
		).set_delay(start_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if cur_dive_bubbles > 0.001:
		_water_tween.tween_method(
			func(v: float): mat.set_shader_parameter("dive_bubble_amount", v),
			cur_dive_bubbles,
			0.0,
			out_dur
		).set_delay(start_delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

func _sync_player_inputs_after_resume() -> void:
	var tree := get_tree()
	if not tree:
		return
	var player = tree.get_first_node_in_group("player")
	if not player or not is_instance_valid(player):
		return

	# If player released right-click (aim) while paused, exit aim cleanly
	if not Input.is_action_pressed("aim"):
		player.set("aim_blocked_until_release", false)
		if player.get("is_aimming") == true:
			var sm = player.get_node_or_null("Statemachine")
			var lock_aim := false
			if sm and sm.current_state:
				if sm.current_state.name == "Reload":
					lock_aim = true
				elif sm.current_state.name == "Aim":
					if sm.current_state.get("is_shot_queued") or (sm.current_state.get("shot_exit_lock_timer") != null and sm.current_state.get("shot_exit_lock_timer") > 0.0):
						lock_aim = true
			if not lock_aim:
				var cam = player.get("camera")
				if cam and cam.has_method("exit_aim"):
					cam.exit_aim()

func _bind_or_build_ui() -> void:
	if not root_control:
		root_control = get_node_or_null("PauseRoot") as Control

	if root_control:
		if not blur_rect:
			blur_rect = root_control.get_node_or_null("BlurBackdrop") as ColorRect
		if not water_rect:
			water_rect = root_control.get_node_or_null("WaterOverlay") as ColorRect
		if not dim_rect:
			dim_rect = root_control.get_node_or_null("DimOverlay") as ColorRect
		if not container_bg:
			container_bg = root_control.get_node_or_null("ContainerBG") as Control
		if not center_container:
			center_container = root_control.get_node_or_null("CenterContainer") as CenterContainer
		if not card_panel:
			card_panel = root_control.find_child("PauseCard", true, false) as PanelContainer
		if not title_lbl:
			title_lbl = root_control.find_child("TitleLabel", true, false) as Label
		if not diff_badge:
			diff_badge = root_control.find_child("DifficultyBadge", true, false) as PanelContainer
		if not diff_lbl:
			diff_lbl = root_control.find_child("DifficultyLabel", true, false) as Label
		if not resume_btn:
			resume_btn = root_control.find_child("ResumeButton", true, false) as Button
		if not load_save_btn:
			load_save_btn = root_control.find_child("LoadSaveButton", true, false) as Button
		if not tutorials_btn:
			tutorials_btn = root_control.find_child("TutorialsButton", true, false) as Button
		if not options_btn:
			options_btn = root_control.find_child("OptionsButton", true, false) as Button
		if not quit_btn:
			quit_btn = root_control.find_child("QuitButton", true, false) as Button
		if not bottom_info_box:
			bottom_info_box = root_control.find_child("BottomInfoVBox", true, false) as Control
		if not description_lbl:
			description_lbl = root_control.find_child("DescriptionLabel", true, false) as Label
		if not select_guide_lbl:
			select_guide_lbl = root_control.find_child("SelectGuideLabel", true, false) as Label
		if not close_guide_lbl:
			close_guide_lbl = root_control.find_child("CloseGuideLabel", true, false) as Label
		if not guides_lbl:
			guides_lbl = root_control.find_child("ButtonGuidesLabel", true, false) as Label
		if not confirm_overlay:
			confirm_overlay = root_control.find_child("ConfirmOverlay", true, false) as Control
		if not confirm_card:
			confirm_card = root_control.find_child("ConfirmCard", true, false) as PanelContainer
		if not confirm_title_lbl:
			confirm_title_lbl = root_control.find_child("ConfirmTitleLabel", true, false) as Label
		if not confirm_msg_lbl:
			confirm_msg_lbl = root_control.find_child("ConfirmMessageLabel", true, false) as Label
		if not confirm_yes_btn:
			confirm_yes_btn = root_control.find_child("ConfirmYesButton", true, false) as Button
		if not confirm_no_btn:
			confirm_no_btn = root_control.find_child("ConfirmNoButton", true, false) as Button

		if card_panel:
			card_panel.pivot_offset = card_panel.size * 0.5
			if not card_panel.resized.is_connected(_on_card_panel_resized):
				card_panel.resized.connect(_on_card_panel_resized)
		if title_lbl:
			title_lbl.pivot_offset = title_lbl.size * 0.5
			if not title_lbl.resized.is_connected(_on_title_lbl_resized):
				title_lbl.resized.connect(_on_title_lbl_resized)
		if confirm_card:
			confirm_card.pivot_offset = confirm_card.size * 0.5
			if not confirm_card.resized.is_connected(_on_confirm_card_resized):
				confirm_card.resized.connect(_on_confirm_card_resized)
		if confirm_overlay:
			confirm_overlay.visible = false

		_connect_button_interactions(resume_btn, "resume", _on_resume_pressed)
		_connect_button_interactions(load_save_btn, "load_save", _on_load_save_pressed)
		_connect_button_interactions(tutorials_btn, "tutorials", _on_tutorials_pressed)
		_connect_button_interactions(options_btn, "options", _on_options_pressed)
		_connect_button_interactions(quit_btn, "quit", _on_quit_pressed)
		_connect_button_interactions(confirm_yes_btn, "quit", _on_confirm_quit_pressed)
		_connect_button_interactions(confirm_no_btn, "quit", _close_quit_confirm)

		_setup_focus_neighbors()
		_refresh_texts_and_difficulty()
	else:
		_build_ui()

func _on_card_panel_resized() -> void:
	if card_panel:
		card_panel.pivot_offset = card_panel.size * 0.5

func _on_title_lbl_resized() -> void:
	if title_lbl:
		title_lbl.pivot_offset = title_lbl.size * 0.5

func _on_confirm_card_resized() -> void:
	if confirm_card:
		confirm_card.pivot_offset = confirm_card.size * 0.5

func _get_menu_buttons() -> Array[Button]:
	var result: Array[Button] = []
	for b in [resume_btn, load_save_btn, tutorials_btn, options_btn, quit_btn]:
		if b and is_instance_valid(b) and b.visible:
			result.append(b)
	return result

func _setup_focus_neighbors() -> void:
	var btns := _get_menu_buttons()
	var count := btns.size()
	for i in range(count):
		var prev_b := btns[(i - 1 + count) % count]
		var next_b := btns[(i + 1) % count]
		btns[i].focus_neighbor_top = btns[i].get_path_to(prev_b)
		btns[i].focus_neighbor_bottom = btns[i].get_path_to(next_b)
	if confirm_yes_btn and confirm_no_btn and is_instance_valid(confirm_yes_btn) and is_instance_valid(confirm_no_btn):
		confirm_yes_btn.focus_neighbor_right = confirm_yes_btn.get_path_to(confirm_no_btn)
		confirm_yes_btn.focus_neighbor_left = confirm_yes_btn.get_path_to(confirm_no_btn)
		confirm_no_btn.focus_neighbor_left = confirm_no_btn.get_path_to(confirm_yes_btn)
		confirm_no_btn.focus_neighbor_right = confirm_no_btn.get_path_to(confirm_yes_btn)

func _move_menu_focus(dir: int) -> void:
	var btns := _get_menu_buttons()
	if btns.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var idx := btns.find(focused)
	if idx == -1:
		idx = 0
	else:
		idx = (idx + dir + btns.size()) % btns.size()
	btns[idx].grab_focus()

func _toggle_confirm_focus() -> void:
	if not confirm_yes_btn or not confirm_no_btn:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused == confirm_yes_btn:
		confirm_no_btn.grab_focus()
	else:
		confirm_yes_btn.grab_focus()

func _connect_button_interactions(btn: Button, key: String, callback: Callable) -> void:
	if not btn or not is_instance_valid(btn):
		return
	btn.pivot_offset = btn.size * 0.5
	if not btn.resized.is_connected(_on_button_resized.bind(btn)):
		btn.resized.connect(_on_button_resized.bind(btn))
	if not btn.mouse_entered.is_connected(_on_button_hovered.bind(btn, key)):
		btn.mouse_entered.connect(_on_button_hovered.bind(btn, key))
	if not btn.mouse_exited.is_connected(_on_button_unhovered.bind(btn)):
		btn.mouse_exited.connect(_on_button_unhovered.bind(btn))
	if not btn.focus_entered.is_connected(_on_button_hovered.bind(btn, key)):
		btn.focus_entered.connect(_on_button_hovered.bind(btn, key))
	if not btn.focus_exited.is_connected(_on_button_unhovered.bind(btn)):
		btn.focus_exited.connect(_on_button_unhovered.bind(btn))
	if not btn.pressed.is_connected(callback):
		btn.pressed.connect(callback)

func _on_button_resized(btn: Button) -> void:
	if is_instance_valid(btn):
		btn.pivot_offset = btn.size * 0.5

func _on_button_hovered(btn: Button, key: String) -> void:
	if not is_instance_valid(btn):
		return
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Hover_Ui")
	btn.pivot_offset = btn.size * 0.5
	var tw := create_tween()
	tw.tween_property(btn, "scale", Vector2(hover_scale, hover_scale), 0.1)
	if not _is_confirm_open:
		_hovered_key = key
		_update_description_text(key)

func _on_button_unhovered(btn: Button) -> void:
	if not is_instance_valid(btn) or not btn.is_inside_tree():
		return
	var vp := btn.get_viewport()
	if not btn.has_focus() and (not vp or not btn.get_global_rect().has_point(vp.get_mouse_position())):
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.1)

func _build_ui() -> void:
	_built_fallback = true
	layer = 122
	root_control = Control.new()
	root_control.name = "PauseRoot"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root_control)

	# 1. Underwater Screen Blur Backdrop
	blur_rect = ColorRect.new()
	blur_rect.name = "BlurBackdrop"
	blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur_shader := load("res://shaders/underwater_camera_effect.gdshader") as Shader
	if not blur_shader:
		blur_shader = load("res://shaders/screen_blur.gdshader") as Shader
	if blur_shader:
		var mat := ShaderMaterial.new()
		mat.shader = blur_shader
		mat.set_shader_parameter("lod", 2.0)
		blur_rect.material = mat
	else:
		blur_rect.color = Color(0.02, 0.02, 0.03, 0.75)
	root_control.add_child(blur_rect)

	# 2. Water Overlay
	water_rect = ColorRect.new()
	water_rect.name = "WaterOverlay"
	water_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	water_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var water_shader := load("res://shaders/volumetric_ocean.gdshader") as Shader
	if water_shader:
		var w_mat := ShaderMaterial.new()
		w_mat.shader = water_shader
		w_mat.set_shader_parameter("opacity", 0.68)
		water_rect.material = w_mat
	else:
		water_rect.color = Color(0.353, 0.761, 1.0, 0.14)
	root_control.add_child(water_rect)

	# 3. Background Dimmer
	dim_rect = ColorRect.new()
	dim_rect.name = "DimOverlay"
	dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim_rect.color = Color(0.04, 0.03, 0.12, 0.48)
	root_control.add_child(dim_rect)

	# 4. Left-Aligned Center Container & Card
	center_container = CenterContainer.new()
	center_container.name = "CenterContainer"
	center_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_container.offset_right = -840.0
	center_container.offset_bottom = -110.0
	root_control.add_child(center_container)

	card_panel = PanelContainer.new()
	card_panel.name = "PauseCard"
	card_panel.custom_minimum_size = Vector2(440, 0)
	card_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card_panel.resized.connect(_on_card_panel_resized)
	center_container.add_child(card_panel)

	var card_margin := MarginContainer.new()
	card_margin.add_theme_constant_override("margin_left", 44)
	card_margin.add_theme_constant_override("margin_right", 44)
	card_margin.add_theme_constant_override("margin_top", 34)
	card_margin.add_theme_constant_override("margin_bottom", 30)
	card_panel.add_child(card_margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	card_margin.add_child(vbox)

	var header_vbox := VBoxContainer.new()
	header_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	header_vbox.add_theme_constant_override("separation", 8)
	vbox.add_child(header_vbox)

	title_lbl = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", Color.WHITE)
	title_lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	title_lbl.add_theme_constant_override("outline_size", 7)
	title_lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW_NAVY)
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 3)
	title_lbl.resized.connect(_on_title_lbl_resized)
	header_vbox.add_child(title_lbl)

	var sep := ColorRect.new()
	sep.color = Color(0.098, 0.086, 0.455, 0.35)
	sep.custom_minimum_size = Vector2(0, 3)
	vbox.add_child(sep)

	var btn_vbox := VBoxContainer.new()
	btn_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_vbox.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_vbox)

	resume_btn = _create_menu_button(btn_vbox, COLOR_MINT_GREEN, "resume", _on_resume_pressed)
	load_save_btn = _create_menu_button(btn_vbox, COLOR_WATER_CYAN, "load_save", _on_load_save_pressed)
	tutorials_btn = _create_menu_button(btn_vbox, COLOR_BORDER_YELLOW, "tutorials", _on_tutorials_pressed)
	options_btn = _create_menu_button(btn_vbox, COLOR_WARM_ORANGE, "options", _on_options_pressed)
	quit_btn = _create_menu_button(btn_vbox, COLOR_CORAL_RED, "quit", _on_quit_pressed)

	# 5. Difficulty Pill Badge in Top-Right Corner
	diff_badge = PanelContainer.new()
	diff_badge.name = "DifficultyBadge"
	diff_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	diff_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	diff_badge.offset_left = -220
	diff_badge.offset_top = 24
	diff_badge.offset_right = -28
	diff_badge.offset_bottom = 60
	var diff_margin := MarginContainer.new()
	diff_margin.add_theme_constant_override("margin_left", 16)
	diff_margin.add_theme_constant_override("margin_right", 16)
	diff_margin.add_theme_constant_override("margin_top", 5)
	diff_margin.add_theme_constant_override("margin_bottom", 5)
	diff_badge.add_child(diff_margin)

	diff_lbl = Label.new()
	diff_lbl.add_theme_font_override("font", font_bold)
	diff_lbl.add_theme_font_size_override("font_size", 16)
	diff_lbl.add_theme_color_override("font_color", Color.WHITE)
	diff_lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	diff_lbl.add_theme_constant_override("outline_size", 5)
	diff_lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW_NAVY)
	diff_lbl.add_theme_constant_override("shadow_offset_x", 2)
	diff_lbl.add_theme_constant_override("shadow_offset_y", 2)
	diff_margin.add_child(diff_lbl)
	root_control.add_child(diff_badge)

	# 6. Center-Bottom Description & Button Guides
	var bottom_vbox := VBoxContainer.new()
	bottom_vbox.name = "BottomInfoVBox"
	bottom_info_box = bottom_vbox
	bottom_vbox.anchor_left = 0.0
	bottom_vbox.anchor_top = 1.0
	bottom_vbox.anchor_right = 1.0
	bottom_vbox.anchor_bottom = 1.0
	bottom_vbox.offset_top = -96.0
	bottom_vbox.offset_bottom = -20.0
	bottom_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_vbox.add_theme_constant_override("separation", 6)
	root_control.add_child(bottom_vbox)

	description_lbl = Label.new()
	description_lbl.name = "DescriptionLabel"
	description_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description_lbl.add_theme_font_override("font", font_bold)
	description_lbl.add_theme_font_size_override("font_size", 20)
	description_lbl.add_theme_color_override("font_color", Color.WHITE)
	description_lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	description_lbl.add_theme_constant_override("outline_size", 5)
	description_lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW_NAVY)
	description_lbl.add_theme_constant_override("shadow_offset_x", 2)
	description_lbl.add_theme_constant_override("shadow_offset_y", 2)
	bottom_vbox.add_child(description_lbl)

	var guides_hbox := HBoxContainer.new()
	guides_hbox.name = "ButtonGuidesHBox"
	guides_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	guides_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guides_hbox.add_theme_constant_override("separation", 24)
	bottom_vbox.add_child(guides_hbox)

	var select_group := HBoxContainer.new()
	select_group.name = "SelectGuideGroup"
	select_group.alignment = BoxContainer.ALIGNMENT_CENTER
	select_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_group.add_theme_constant_override("separation", 8)
	guides_hbox.add_child(select_group)

	var e_badge := _create_prompt_badge("E", "SelectKeyBadge")
	select_group.add_child(e_badge)
	select_guide_lbl = _create_guide_label("SelectGuideLabel", "Select")
	select_group.add_child(select_guide_lbl)

	var close_group := HBoxContainer.new()
	close_group.name = "CloseGuideGroup"
	close_group.alignment = BoxContainer.ALIGNMENT_CENTER
	close_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_group.add_theme_constant_override("separation", 8)
	guides_hbox.add_child(close_group)

	var q_badge := _create_prompt_badge("Q", "CloseQKeyBadge")
	close_group.add_child(q_badge)
	var slash_lbl := _create_guide_label("CloseSlashLabel", "/")
	slash_lbl.add_theme_color_override("font_color", Color.WHITE)
	close_group.add_child(slash_lbl)
	var esc_badge := _create_prompt_badge("ESC", "CloseEscKeyBadge")
	close_group.add_child(esc_badge)
	close_guide_lbl = _create_guide_label("CloseGuideLabel", "Close")
	close_group.add_child(close_guide_lbl)

	# 7. Quit Confirm Overlay
	confirm_overlay = ColorRect.new()
	confirm_overlay.name = "ConfirmOverlay"
	confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_overlay.color = Color(0.02, 0.02, 0.08, 0.62)
	confirm_overlay.visible = false
	root_control.add_child(confirm_overlay)

	var confirm_center := CenterContainer.new()
	confirm_center.name = "ConfirmCenter"
	confirm_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_overlay.add_child(confirm_center)

	confirm_card = PanelContainer.new()
	confirm_card.name = "ConfirmCard"
	confirm_card.custom_minimum_size = Vector2(440, 0)
	if StyleBoxFancyScript:
		var fancy := StyleBoxFancyScript.new()
		fancy.color = COLOR_CARD_CORAL
		fancy.skew = Vector2(-0.07, 0.0)
		fancy.corner_radius_top_left = 38
		fancy.corner_radius_top_right = 38
		fancy.corner_radius_bottom_right = 38
		fancy.corner_radius_bottom_left = 38
		fancy.shadow_enabled = true
		fancy.shadow_color = COLOR_CARD_SHADOW
		fancy.shadow_offset = Vector2(4.0, 5.0)
		fancy.shadow_spread = Vector2(14.0, 14.0)
		fancy.shadow_blur = 0.0
		confirm_card.add_theme_stylebox_override("panel", fancy)
	confirm_card.resized.connect(_on_confirm_card_resized)
	confirm_center.add_child(confirm_card)

	var c_margin := MarginContainer.new()
	c_margin.add_theme_constant_override("margin_left", 36)
	c_margin.add_theme_constant_override("margin_right", 36)
	c_margin.add_theme_constant_override("margin_top", 28)
	c_margin.add_theme_constant_override("margin_bottom", 28)
	confirm_card.add_child(c_margin)

	var c_vbox := VBoxContainer.new()
	c_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vbox.add_theme_constant_override("separation", 16)
	c_margin.add_child(c_vbox)

	confirm_title_lbl = Label.new()
	confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_title_lbl.add_theme_font_override("font", font_vcd_bold)
	confirm_title_lbl.add_theme_font_size_override("font_size", 32)
	confirm_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	confirm_title_lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	confirm_title_lbl.add_theme_constant_override("outline_size", 6)
	c_vbox.add_child(confirm_title_lbl)

	confirm_msg_lbl = Label.new()
	confirm_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_msg_lbl.add_theme_font_override("font", font_bold)
	confirm_msg_lbl.add_theme_font_size_override("font_size", 18)
	confirm_msg_lbl.add_theme_color_override("font_color", Color.WHITE)
	confirm_msg_lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	confirm_msg_lbl.add_theme_constant_override("outline_size", 4)
	c_vbox.add_child(confirm_msg_lbl)

	var c_hbox := HBoxContainer.new()
	c_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	c_hbox.add_theme_constant_override("separation", 16)
	c_vbox.add_child(c_hbox)

	confirm_yes_btn = _create_menu_button(c_hbox, COLOR_CORAL_RED, "quit", _on_confirm_quit_pressed)
	confirm_yes_btn.custom_minimum_size = Vector2(160, 48)
	confirm_no_btn = _create_menu_button(c_hbox, COLOR_MINT_GREEN, "quit", _close_quit_confirm)
	confirm_no_btn.custom_minimum_size = Vector2(160, 48)

	_setup_focus_neighbors()
	_refresh_texts_and_difficulty()

func _create_menu_button(parent: Control, base_color: Color, key: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.add_theme_font_override("font", font_bold)
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_focus_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.95, 1.0, 1.0))
	btn.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	btn.add_theme_constant_override("outline_size", 6)
	btn.add_theme_color_override("font_shadow_color", COLOR_SHADOW_NAVY)
	btn.add_theme_constant_override("shadow_offset_x", 2)
	btn.add_theme_constant_override("shadow_offset_y", 2)
	btn.custom_minimum_size = Vector2(300, 52)
	btn.focus_mode = Control.FOCUS_ALL

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = base_color
	btn_normal.border_color = COLOR_DEEP_NAVY
	btn_normal.set_border_width_all(3)
	btn_normal.corner_radius_top_left = 12
	btn_normal.corner_radius_bottom_right = 12
	btn_normal.corner_radius_top_right = 24
	btn_normal.corner_radius_bottom_left = 24
	btn_normal.shadow_color = COLOR_SHADOW_NAVY
	btn_normal.shadow_size = 0
	btn_normal.shadow_offset = Vector2(4, 5)

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = base_color.lightened(0.14)
	btn_hover.border_color = Color.WHITE

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = base_color.darkened(0.18)
	btn_pressed.shadow_offset = Vector2(2, 2)

	btn.add_theme_stylebox_override("normal", btn_normal)
	btn.add_theme_stylebox_override("hover", btn_hover)
	btn.add_theme_stylebox_override("focus", btn_hover)
	btn.add_theme_stylebox_override("pressed", btn_pressed)

	_connect_button_interactions(btn, key, callback)
	parent.add_child(btn)
	return btn

func _get_language() -> String:
	var tree := get_tree()
	if tree and tree.root.has_node("GameManager"):
		return tree.root.get_node("GameManager").selected_language
	return "en"

func _get_option_description(key: String, lang: String) -> String:
	var is_th := (lang == "th")
	match key:
		"resume":
			return "กลับเข้าสู่การเล่นต่อจากจุดที่หยุดไว้" if is_th else "Return to the game right where you left off."
		"load_save":
			return "โหลดข้อมูลเกมที่บันทึกไว้ก่อนหน้า (กำลังพัฒนา)" if is_th else "Load a previously saved game checkpoint. (Coming soon)"
		"tutorials":
			return "ดูวิธีบังคับ กลไกการเล่น และเคล็ดลับเอาตัวรอด (กำลังพัฒนา)" if is_th else "Review controls, mechanics, and survival tips. (Coming soon)"
		"options":
			return "ปรับแต่งเสียง ความไวกล้อง และการแสดงผล (กำลังพัฒนา)" if is_th else "Adjust audio, camera sensitivity, and display settings. (Coming soon)"
		"quit":
			return "ออกจากการเล่นรอบนี้และกลับไปยังหน้าเมนูหลัก" if is_th else "Leave the current run and return to the main menu."
		_:
			return ""

func _update_description_text(key: String) -> void:
	if not description_lbl:
		return
	var lang := _get_language()
	description_lbl.add_theme_font_override("font", font_bold)
	description_lbl.text = _get_option_description(key, lang)

func _create_prompt_badge(key_text: String, node_name: String) -> Control:
	var badge: Control = InteractionPromptBadgeScript.new()
	badge.name = node_name
	badge.set("prompt_key", key_text)
	return badge

func _create_guide_label(node_name: String, initial_text: String) -> Label:
	var lbl := Label.new()
	lbl.name = node_name
	lbl.text = initial_text
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font_vcd_bold)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", COLOR_ACCENT_YELLOW)
	lbl.add_theme_color_override("font_outline_color", COLOR_DEEP_NAVY)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", COLOR_SHADOW_NAVY)
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl

func _update_guides_text() -> void:
	var lang := _get_language()
	var is_th := (lang == "th")
	var guide_font := font_footer_th if is_th else font_footer_en

	if select_guide_lbl:
		if guide_font:
			select_guide_lbl.add_theme_font_override("font", guide_font)
		if _is_confirm_open:
			select_guide_lbl.text = "ยืนยัน" if is_th else "Confirm"
		else:
			select_guide_lbl.text = "เลือก" if is_th else "Select"

	if close_guide_lbl:
		if guide_font:
			close_guide_lbl.add_theme_font_override("font", guide_font)
		if _is_confirm_open:
			close_guide_lbl.text = "ยกเลิก" if is_th else "Cancel"
		else:
			close_guide_lbl.text = "ปิด" if is_th else "Close"

	if guides_lbl:
		if guide_font:
			guides_lbl.add_theme_font_override("font", guide_font)
		if _is_confirm_open:
			guides_lbl.text = "[ E ] ยืนยัน   |   [ Q / ESC ] ยกเลิก" if is_th else "[ E ] Confirm   |   [ Q / ESC ] Cancel"
		else:
			guides_lbl.text = "[ E ] เลือก   |   [ Q / ESC ] ปิด" if is_th else "[ E ] Select   |   [ Q / ESC ] Close"

func _refresh_texts_and_difficulty() -> void:
	var lang := "en"
	var is_expert := true
	var tree := get_tree()
	if tree and tree.root.has_node("GameManager"):
		var gm = tree.root.get_node("GameManager")
		lang = gm.selected_language
		is_expert = (gm.difficulty == gm.Difficulty.EXPERT)

	if title_lbl:
		if lang == "th":
			if font_title_th:
				title_lbl.add_theme_font_override("font", font_title_th)
			if _built_fallback:
				title_lbl.add_theme_font_size_override("font_size", 46)
			title_lbl.text = "หยุดเกมชั่วคราว"
		else:
			if font_title_en:
				title_lbl.add_theme_font_override("font", font_title_en)
			if _built_fallback:
				title_lbl.add_theme_font_size_override("font_size", 54)
			title_lbl.text = "PAUSED"

	if diff_badge and diff_lbl:
		var badge_color := expert_badge_color if is_expert else casual_badge_color
		if diff_badge.has_theme_stylebox_override("panel"):
			var existing_sb := diff_badge.get_theme_stylebox("panel")
			if existing_sb is StyleBoxFlat:
				var sb_copy := existing_sb.duplicate() as StyleBoxFlat
				sb_copy.bg_color = badge_color
				diff_badge.add_theme_stylebox_override("panel", sb_copy)
			elif existing_sb and "color" in existing_sb:
				var sb_copy := existing_sb.duplicate()
				sb_copy.set("color", badge_color)
				diff_badge.add_theme_stylebox_override("panel", sb_copy)
		else:
			var diff_style := StyleBoxFlat.new()
			diff_style.border_color = COLOR_DEEP_NAVY
			diff_style.set_border_width_all(3)
			diff_style.corner_radius_top_left = 12
			diff_style.corner_radius_bottom_right = 12
			diff_style.corner_radius_top_right = 24
			diff_style.corner_radius_bottom_left = 24
			diff_style.shadow_color = COLOR_SHADOW_NAVY
			diff_style.shadow_size = 0
			diff_style.shadow_offset = Vector2(3, 4)
			diff_style.bg_color = badge_color
			diff_badge.add_theme_stylebox_override("panel", diff_style)

		if is_expert:
			diff_lbl.text = "MODE: EXPERT" if lang != "th" else "ระดับความยาก: ผู้เชี่ยวชาญ (EXPERT)"
		else:
			diff_lbl.text = "MODE: CASUAL" if lang != "th" else "ระดับความยาก: แคชชวล (CASUAL)"

	if resume_btn:
		resume_btn.text = "Resume" if lang != "th" else "เล่นต่อ"
	if load_save_btn:
		load_save_btn.text = "Load Save" if lang != "th" else "โหลดเซฟ"
	if tutorials_btn:
		tutorials_btn.text = "Tutorials" if lang != "th" else "วิธีเล่น"
	if options_btn:
		options_btn.text = "Options" if lang != "th" else "ตั้งค่า"
	if quit_btn:
		quit_btn.text = "Quit" if lang != "th" else "กลับเมนูหลัก"

	if confirm_title_lbl:
		confirm_title_lbl.add_theme_font_override("font", font_title_th if lang == "th" else font_title_en)
		confirm_title_lbl.text = "กลับสู่เมนูหลัก?" if lang == "th" else "Quit to Main Menu?"
	if confirm_msg_lbl:
		confirm_msg_lbl.add_theme_font_override("font", font_bold)
		confirm_msg_lbl.text = "ความคืบหน้าในรอบนี้ที่ยังไม่ได้บันทึกจะหายไป ต้องการออกหรือไม่?" if lang == "th" else "Unsaved progress in this run will be lost. Return to Main Menu?"
	if confirm_yes_btn:
		confirm_yes_btn.text = "Quit" if lang != "th" else "ยืนยัน"
	if confirm_no_btn:
		confirm_no_btn.text = "Cancel" if lang != "th" else "ยกเลิก"

	_update_description_text(_hovered_key)
	_update_guides_text()

func _on_resume_pressed() -> void:
	resume_game()

func _on_placeholder_pressed(btn: Button, feature_en: String, feature_th: String) -> void:
	if _is_transitioning or _is_confirm_open:
		return
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Cancel_UI")
	if btn and is_instance_valid(btn):
		btn.pivot_offset = btn.size * 0.5
		var base_scale := Vector2(hover_scale, hover_scale)
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(hover_scale * 0.94, hover_scale * 0.94), 0.06)
		tw.tween_property(btn, "scale", base_scale, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if description_lbl:
		var lang := _get_language()
		description_lbl.text = ("%s ยังไม่เปิดใช้งานในเวอร์ชันนี้" % feature_th) if lang == "th" else ("%s is not implemented yet." % feature_en)

func _on_load_save_pressed() -> void:
	_on_placeholder_pressed(load_save_btn, "Load Save", "โหลดเซฟ")

func _on_tutorials_pressed() -> void:
	_on_placeholder_pressed(tutorials_btn, "Tutorials", "วิธีเล่น")

func _on_options_pressed() -> void:
	_on_placeholder_pressed(options_btn, "Options", "ตั้งค่า")

func _on_quit_pressed() -> void:
	if _is_transitioning or _is_confirm_open:
		return
	_open_quit_confirm()

func _open_quit_confirm() -> void:
	if not confirm_overlay:
		_on_confirm_quit_pressed()
		return
	_is_confirm_open = true
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Confirm_UI")
	_update_guides_text()

	confirm_overlay.visible = true
	confirm_overlay.modulate.a = 0.0
	if confirm_card:
		confirm_card.pivot_offset = confirm_card.size * 0.5
		confirm_card.scale = Vector2(0.86, 0.86)

	if _confirm_tween and _confirm_tween.is_valid():
		_confirm_tween.kill()
	_confirm_tween = create_tween().set_parallel(true)
	_confirm_tween.tween_property(confirm_overlay, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if confirm_card:
		_confirm_tween.tween_property(confirm_card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_confirm_tween.chain().tween_callback(func():
		if confirm_no_btn and is_instance_valid(confirm_no_btn):
			confirm_no_btn.grab_focus()
	)

func _close_quit_confirm() -> void:
	if not _is_confirm_open:
		return
	_is_confirm_open = false
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Cancel_UI")
	_update_guides_text()

	if _confirm_tween and _confirm_tween.is_valid():
		_confirm_tween.kill()
	if confirm_overlay:
		_confirm_tween = create_tween().set_parallel(true)
		_confirm_tween.tween_property(confirm_overlay, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if confirm_card:
			_confirm_tween.tween_property(confirm_card, "scale", Vector2(0.88, 0.88), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_confirm_tween.chain().tween_callback(func():
			if confirm_overlay:
				confirm_overlay.visible = false
			if quit_btn and is_instance_valid(quit_btn):
				quit_btn.grab_focus()
		)
	elif quit_btn and is_instance_valid(quit_btn):
		quit_btn.grab_focus()

func _on_confirm_quit_pressed() -> void:
	if _is_transitioning:
		return
	if typeof(SoundManager) != TYPE_NIL:
		SoundManager.play_2d("Confirm_UI")
	force_close()
	var tree := get_tree()
	if tree:
		if tree.root.has_node("GameManager"):
			tree.root.get_node("GameManager").restart_game_to_disclaimer()
		else:
			tree.change_scene_to_file("res://scenes/startup.tscn")
