@tool
class_name InteractionPointHUD
extends Control

## InteractionPointHUD
## AAA-style, clean, semi-transparent circular interaction points separated into
## two independently customizable categories:
## 1. Interactables / Non-Combat (waypoints, talkable NPCs, interactable objectives)
## 2. Enemies / Combat (takedownable zombies, combat interaction prompts)
##
## Features:
## - Distant state: minimalist circular pip with soft core and subtle breathing pulse.
## - In-range state: smoothly expands into an action badge displaying the key prompt inside.
## - Off-screen navigation: for non-combat objectives, clamps to screen borders with a directional pointer.
## - Ultra-performance: zero external textures; 100% procedural 2D vector drawing via _draw().

const DEFAULT_FONT: Font = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")

# -----------------------------------------------------------------------------
# Category 1: Interactables / Non-Combat (Waypoints, Talkable NPCs, Objectives)
# -----------------------------------------------------------------------------
@export_category("Interactables / Non-Combat")

@export_subgroup("Colors", "interactable_")
@export var interactable_ring_color: Color = Color(0.987, 0.831, 0.13, 0.95):
	set(v):
		interactable_ring_color = v
		queue_redraw()
@export var interactable_core_dot_color: Color = Color(1.0, 0.97, 0.88, 0.85):
	set(v):
		interactable_core_dot_color = v
		queue_redraw()
@export var interactable_inner_bg_color: Color = Color(0.04, 0.08, 0.22, 0.82):
	set(v):
		interactable_inner_bg_color = v
		queue_redraw()
@export var interactable_shadow_color: Color = Color(0.0, 0.06, 0.22, 0.75):
	set(v):
		interactable_shadow_color = v
		queue_redraw()
@export var interactable_key_text_color: Color = Color.WHITE:
	set(v):
		interactable_key_text_color = v
		queue_redraw()

@export_subgroup("Geometry & Sizing", "interactable_")
@export_range(3.0, 32.0, 0.5) var interactable_distant_ring_radius: float = 8.5:
	set(v):
		interactable_distant_ring_radius = maxf(1.0, v)
		queue_redraw()
@export_range(1.0, 16.0, 0.2) var interactable_distant_core_radius: float = 3.2:
	set(v):
		interactable_distant_core_radius = maxf(0.5, v)
		queue_redraw()
@export_range(0.5, 6.0, 0.1) var interactable_distant_ring_width: float = 1.8:
	set(v):
		interactable_distant_ring_width = maxf(0.5, v)
		queue_redraw()
@export_range(8.0, 48.0, 0.5) var interactable_in_range_radius: float = 16.0:
	set(v):
		interactable_in_range_radius = maxf(4.0, v)
		queue_redraw()
@export_range(0.5, 8.0, 0.1) var interactable_in_range_ring_width: float = 2.4:
	set(v):
		interactable_in_range_ring_width = maxf(0.5, v)
		queue_redraw()
@export_range(16.0, 150.0, 1.0) var interactable_screen_edge_padding: float = 48.0:
	set(v):
		interactable_screen_edge_padding = maxf(8.0, v)
		queue_redraw()

@export_subgroup("Typography & Prompts", "interactable_")
@export var interactable_prompt_font: Font = DEFAULT_FONT:
	set(v):
		interactable_prompt_font = v
		queue_redraw()
@export_range(8, 48, 1) var interactable_prompt_font_size: int = 16:
	set(v):
		interactable_prompt_font_size = maxi(6, v)
		queue_redraw()
@export_range(8, 36, 1) var interactable_distance_font_size: int = 13:
	set(v):
		interactable_distance_font_size = maxi(6, v)
		queue_redraw()
@export var interactable_prompt_key: String = "F":
	set(v):
		interactable_prompt_key = v
		queue_redraw()
@export var interactable_show_edge_distance: bool = true:
	set(v):
		interactable_show_edge_distance = v
		queue_redraw()

@export_subgroup("Animation & 3D Offsets", "interactable_")
@export_range(0.0, 10.0, 0.1) var interactable_pulse_speed: float = 2.8
@export_range(0.0, 0.3, 0.01) var interactable_pulse_scale_amount: float = 0.04:
	set(v):
		interactable_pulse_scale_amount = clampf(v, 0.0, 0.3)
		queue_redraw()
@export_range(1.0, 20.0, 0.5) var interactable_transition_speed: float = 7.0
@export_range(1.0, 20.0, 0.5) var interactable_fade_speed: float = 4.0
@export_range(0.08, 0.8, 0.02) var interactable_pop_out_duration: float = 0.24
@export_range(1.05, 2.2, 0.05) var interactable_pop_out_overshoot_scale: float = 1.45
@export_range(0.0, 150.0, 2.0) var interactable_pop_out_scatter_radius: float = 40.0
@export_range(-2.0, 3.0, 0.05) var interactable_height_offset: float = 0.45

# -----------------------------------------------------------------------------
# Category 2: Enemies / Combat (Takedowns, Combat Prompts)
# -----------------------------------------------------------------------------
@export_category("Enemies / Combat")

@export_subgroup("Colors", "enemy_")
@export var enemy_ring_color: Color = Color(0.4, 0.95, 0.85, 0.95):
	set(v):
		enemy_ring_color = v
		queue_redraw()
@export var enemy_core_dot_color: Color = Color(1.0, 0.97, 0.88, 0.85):
	set(v):
		enemy_core_dot_color = v
		queue_redraw()
@export var enemy_inner_bg_color: Color = Color(0.04, 0.08, 0.22, 0.82):
	set(v):
		enemy_inner_bg_color = v
		queue_redraw()
@export var enemy_shadow_color: Color = Color(0.0, 0.06, 0.22, 0.75):
	set(v):
		enemy_shadow_color = v
		queue_redraw()
@export var enemy_key_text_color: Color = Color.WHITE:
	set(v):
		enemy_key_text_color = v
		queue_redraw()

@export_subgroup("Geometry & Sizing", "enemy_")
@export_range(3.0, 32.0, 0.5) var enemy_distant_ring_radius: float = 8.5:
	set(v):
		enemy_distant_ring_radius = maxf(1.0, v)
		queue_redraw()
@export_range(1.0, 16.0, 0.2) var enemy_distant_core_radius: float = 3.2:
	set(v):
		enemy_distant_core_radius = maxf(0.5, v)
		queue_redraw()
@export_range(0.5, 6.0, 0.1) var enemy_distant_ring_width: float = 1.8:
	set(v):
		enemy_distant_ring_width = maxf(0.5, v)
		queue_redraw()
@export_range(8.0, 48.0, 0.5) var enemy_in_range_radius: float = 16.0:
	set(v):
		enemy_in_range_radius = maxf(4.0, v)
		queue_redraw()
@export_range(0.5, 8.0, 0.1) var enemy_in_range_ring_width: float = 2.4:
	set(v):
		enemy_in_range_ring_width = maxf(0.5, v)
		queue_redraw()

@export_subgroup("Typography & Prompts", "enemy_")
@export var enemy_prompt_font: Font = DEFAULT_FONT:
	set(v):
		enemy_prompt_font = v
		queue_redraw()
@export_range(8, 48, 1) var enemy_prompt_font_size: int = 16:
	set(v):
		enemy_prompt_font_size = maxi(6, v)
		queue_redraw()
@export var enemy_prompt_key: String = "E":
	set(v):
		enemy_prompt_key = v
		queue_redraw()

@export_subgroup("Animation & 3D Offsets", "enemy_")
@export_range(0.0, 10.0, 0.1) var enemy_pulse_speed: float = 3.2
@export_range(0.0, 0.3, 0.01) var enemy_pulse_scale_amount: float = 0.05:
	set(v):
		enemy_pulse_scale_amount = clampf(v, 0.0, 0.3)
		queue_redraw()
@export_range(1.0, 20.0, 0.5) var enemy_transition_speed: float = 8.0
@export_range(1.0, 20.0, 0.5) var enemy_fade_speed: float = 5.0
@export_range(0.08, 0.8, 0.02) var enemy_pop_out_duration: float = 0.22
@export_range(1.05, 2.2, 0.05) var enemy_pop_out_overshoot_scale: float = 1.45
@export_range(0.0, 150.0, 2.0) var enemy_pop_out_scatter_radius: float = 40.0
@export_range(-2.0, 3.0, 0.05) var enemy_height_offset: float = 0.28
@export_range(5.0, 80.0, 1.0) var enemy_max_distance: float = 25.0

# -----------------------------------------------------------------------------
# Category 3: Editor Preview
# -----------------------------------------------------------------------------
@export_category("Editor Preview")
@export var editor_preview_enabled: bool = false:
	set(v):
		editor_preview_enabled = v
		queue_redraw()

const PROPERTY_DEFAULTS: Dictionary = {
	"interactable_ring_color": Color(0.987, 0.831, 0.13, 0.95),
	"interactable_core_dot_color": Color(1.0, 0.97, 0.88, 0.85),
	"interactable_inner_bg_color": Color(0.04, 0.08, 0.22, 0.82),
	"interactable_shadow_color": Color(0.0, 0.06, 0.22, 0.75),
	"interactable_key_text_color": Color.WHITE,
	"interactable_distant_ring_radius": 8.5,
	"interactable_distant_core_radius": 3.2,
	"interactable_distant_ring_width": 1.8,
	"interactable_in_range_radius": 16.0,
	"interactable_in_range_ring_width": 2.4,
	"interactable_screen_edge_padding": 48.0,
	"interactable_prompt_font": DEFAULT_FONT,
	"interactable_prompt_font_size": 16,
	"interactable_distance_font_size": 13,
	"interactable_prompt_key": "F",
	"interactable_show_edge_distance": true,
	"interactable_pulse_speed": 2.8,
	"interactable_pulse_scale_amount": 0.04,
	"interactable_transition_speed": 7.0,
	"interactable_fade_speed": 4.0,
	"interactable_pop_out_duration": 0.24,
	"interactable_pop_out_overshoot_scale": 1.45,
	"interactable_pop_out_scatter_radius": 40.0,
	"interactable_height_offset": 0.45,
	"enemy_ring_color": Color(0.4, 0.95, 0.85, 0.95),
	"enemy_core_dot_color": Color(1.0, 0.97, 0.88, 0.85),
	"enemy_inner_bg_color": Color(0.04, 0.08, 0.22, 0.82),
	"enemy_shadow_color": Color(0.0, 0.06, 0.22, 0.75),
	"enemy_key_text_color": Color.WHITE,
	"enemy_distant_ring_radius": 8.5,
	"enemy_distant_core_radius": 3.2,
	"enemy_distant_ring_width": 1.8,
	"enemy_in_range_radius": 16.0,
	"enemy_in_range_ring_width": 2.4,
	"enemy_prompt_font": DEFAULT_FONT,
	"enemy_prompt_font_size": 16,
	"enemy_prompt_key": "E",
	"enemy_pulse_speed": 3.2,
	"enemy_pulse_scale_amount": 0.05,
	"enemy_transition_speed": 8.0,
	"enemy_fade_speed": 5.0,
	"enemy_pop_out_duration": 0.22,
	"enemy_pop_out_overshoot_scale": 1.45,
	"enemy_pop_out_scatter_radius": 40.0,
	"enemy_height_offset": 0.28,
	"enemy_max_distance": 25.0,
}

# Internal State Cache
const MAX_CONCURRENT_POP_OUTS: int = 6

var _interactable_pulse_time: float = 0.0
var _enemy_pulse_time: float = 0.0
var _merchant_in_range_t: float = 0.0
var _merchant_alpha: float = 0.0
var _last_merchant_screen_pos: Vector2 = Vector2.ZERO
var _has_last_merchant_screen_pos: bool = false
var _enemy_states: Dictionary = {} # enemy_id -> { "alpha": float, "in_range_t": float, "last_screen_pos": Vector2, "has_screen_pos": bool }
var _pop_out_anims: Array[Dictionary] = []
var _active_pop_out_ids: Dictionary = {} # target_id -> int (active burst ref count)

func _ensure_defaults() -> void:
	for prop in PROPERTY_DEFAULTS:
		if get(prop) == null:
			set(prop, PROPERTY_DEFAULTS[prop])

func _ready() -> void:
	_ensure_defaults()
	add_to_group("interaction_point_hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Engine.is_editor_hint():
		set_anchors_preset(Control.PRESET_FULL_RECT)
		z_index = 5

func _process(delta: float) -> void:
	_ensure_defaults()
	_interactable_pulse_time += delta * interactable_pulse_speed
	_enemy_pulse_time += delta * enemy_pulse_speed

	if Engine.is_editor_hint():
		if editor_preview_enabled and visible:
			queue_redraw()
		return

	# Determine if HUD should be active
	var gm = get_tree().root.get_node_or_null("GameManager") if get_tree() and get_tree().root else null
	if gm and "show_gameplay_ui" in gm and not gm.show_gameplay_ui:
		visible = false
		return

	visible = true
	queue_redraw()

func _draw() -> void:
	_ensure_defaults()
	if Engine.is_editor_hint():
		if editor_preview_enabled:
			_draw_editor_preview()
		return

	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if not cam:
		return

	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D if get_tree() else null
	var gm = get_tree().root.get_node_or_null("GameManager") if get_tree() and get_tree().root else null
	var delta: float = get_process_delta_time()
	var vp_rect: Rect2 = get_viewport_rect()

	# 1. Render Non-Combat Interactable Points (Merchant quest, waypoints, NPCs)
	_draw_merchant_point(cam, player, gm, vp_rect, delta)

	# 2. Render Combat / Enemy Interaction Points (Takedownable zombies)
	_draw_takedown_points(cam, player, delta)

	# 3. Render Overshoot Pop-Out Confirmations (stays in in-range mode, never reverts to Pip)
	_draw_pop_out_animations(cam, vp_rect, delta)

# -----------------------------------------------------------------------------
# Public Trigger API & Multi-Press Stacking (Overshoot Pop-Out)
# -----------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _pop_out_anims.is_empty():
		return
	if event.is_echo() or not event.is_pressed():
		return

	var is_takedown_press: bool = event.is_action_pressed("Takedown") or (event is InputEventKey and (event.keycode == KEY_E or event.physical_keycode == KEY_E))
	var is_merchant_press: bool = event.is_action_pressed("Pickup") or (event is InputEventKey and (event.keycode == KEY_F or event.physical_keycode == KEY_F))
	if not is_takedown_press and not is_merchant_press:
		return

	var latest_by_cat: Dictionary = {}
	for anim in _pop_out_anims:
		var cat: String = anim["category"]
		if (cat == "enemy" and is_takedown_press) or (cat == "merchant" and is_merchant_press):
			latest_by_cat[cat] = anim

	for cat in latest_by_cat:
		var src: Dictionary = latest_by_cat[cat]
		var scatter: float = interactable_pop_out_scatter_radius if cat == "merchant" else enemy_pop_out_scatter_radius
		_enqueue_pop_out(
			src["id"],
			src["target"],
			src["world_pos"],
			cat,
			src["prompt_key"],
			src["duration"],
			src["overshoot"],
			src.get("has_screen_pos", false),
			src.get("base_screen_pos", src.get("screen_pos", Vector2.ZERO)),
			scatter
		)

func trigger_merchant_pop_out(merchant: Node3D) -> void:
	_ensure_defaults()
	if not merchant or not is_instance_valid(merchant):
		return
	var iid: int = merchant.get_instance_id()
	var interact_pos: Vector3 = merchant.global_position + Vector3(0.0, 1.0, 0.85)
	if merchant.has_method("_get_interaction_point"):
		interact_pos = merchant._get_interaction_point()
	elif merchant.has_node("ShopTriggerArea"):
		interact_pos = merchant.get_node("ShopTriggerArea").global_position
	var world_pos: Vector3 = interact_pos + Vector3(0.0, interactable_height_offset, 0.0)

	_merchant_alpha = 0.0
	_merchant_in_range_t = 0.0
	_enqueue_pop_out(
		iid,
		merchant,
		world_pos,
		"merchant",
		interactable_prompt_key,
		interactable_pop_out_duration,
		interactable_pop_out_overshoot_scale,
		_has_last_merchant_screen_pos,
		_last_merchant_screen_pos
	)

func trigger_enemy_pop_out(enemy: Node3D) -> void:
	_ensure_defaults()
	if not enemy or not is_instance_valid(enemy):
		return
	var iid: int = enemy.get_instance_id()
	var world_pos: Vector3 = enemy.global_position + Vector3(0.0, 1.7, 0.0)
	if enemy.has_method("get_head_position"):
		var head_p: Vector3 = enemy.get_head_position()
		if head_p.distance_squared_to(enemy.global_position) > 0.05:
			world_pos = head_p + Vector3(0.0, enemy_height_offset, 0.0)

	var has_cached_pos: bool = false
	var cached_pos: Vector2 = Vector2.ZERO
	if _enemy_states.has(iid):
		var st: Dictionary = _enemy_states[iid]
		has_cached_pos = st.get("has_screen_pos", false)
		cached_pos = st.get("last_screen_pos", Vector2.ZERO)

	_enemy_states.erase(iid)
	_enqueue_pop_out(
		iid,
		enemy,
		world_pos,
		"enemy",
		enemy_prompt_key,
		enemy_pop_out_duration,
		enemy_pop_out_overshoot_scale,
		has_cached_pos,
		cached_pos
	)

func _enqueue_pop_out(iid: int, target: Node3D, fallback_world_pos: Vector3, category: String, prompt_key: String, duration: float, overshoot_scale: float, use_cached_screen: bool = false, cached_screen_pos: Vector2 = Vector2.ZERO, scatter_radius: float = 0.0) -> void:
	while _pop_out_anims.size() >= MAX_CONCURRENT_POP_OUTS:
		var oldest: Dictionary = _pop_out_anims.pop_front()
		var old_id: int = oldest["id"]
		var count: int = int(_active_pop_out_ids.get(old_id, 1)) - 1
		if count <= 0:
			_active_pop_out_ids.erase(old_id)
		else:
			_active_pop_out_ids[old_id] = count

	var has_screen_pos: bool = use_cached_screen
	var base_screen_pos: Vector2 = cached_screen_pos
	if not has_screen_pos:
		var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
		if cam and not cam.is_position_behind(fallback_world_pos):
			base_screen_pos = cam.unproject_position(fallback_world_pos)
			has_screen_pos = true

	var locked_screen_pos: Vector2 = base_screen_pos
	if has_screen_pos and scatter_radius > 0.0:
		locked_screen_pos += Vector2.from_angle(randf() * TAU) * randf_range(scatter_radius * 0.45, scatter_radius)

	_active_pop_out_ids[iid] = int(_active_pop_out_ids.get(iid, 0)) + 1
	_pop_out_anims.append({
		"id": iid,
		"target": target,
		"world_pos": fallback_world_pos,
		"base_screen_pos": base_screen_pos,
		"screen_pos": locked_screen_pos,
		"has_screen_pos": has_screen_pos,
		"category": category,
		"prompt_key": prompt_key,
		"elapsed": 0.0,
		"duration": maxf(0.05, duration),
		"overshoot": maxf(1.05, overshoot_scale),
	})
	queue_redraw()

# -----------------------------------------------------------------------------
# Style Builders
# -----------------------------------------------------------------------------
func _get_interactable_style() -> Dictionary:
	return {
		"ring_color": interactable_ring_color,
		"core_dot_color": interactable_core_dot_color,
		"inner_bg_color": interactable_inner_bg_color,
		"shadow_color": interactable_shadow_color,
		"key_text_color": interactable_key_text_color,
		"distant_ring_radius": interactable_distant_ring_radius,
		"distant_core_radius": interactable_distant_core_radius,
		"distant_ring_width": interactable_distant_ring_width,
		"in_range_radius": interactable_in_range_radius,
		"in_range_ring_width": interactable_in_range_ring_width,
		"prompt_font": interactable_prompt_font if interactable_prompt_font else ThemeDB.fallback_font,
		"prompt_font_size": interactable_prompt_font_size,
		"pulse_scale_amount": interactable_pulse_scale_amount,
	}

func _get_enemy_style() -> Dictionary:
	return {
		"ring_color": enemy_ring_color,
		"core_dot_color": enemy_core_dot_color,
		"inner_bg_color": enemy_inner_bg_color,
		"shadow_color": enemy_shadow_color,
		"key_text_color": enemy_key_text_color,
		"distant_ring_radius": enemy_distant_ring_radius,
		"distant_core_radius": enemy_distant_core_radius,
		"distant_ring_width": enemy_distant_ring_width,
		"in_range_radius": enemy_in_range_radius,
		"in_range_ring_width": enemy_in_range_ring_width,
		"prompt_font": enemy_prompt_font if enemy_prompt_font else ThemeDB.fallback_font,
		"prompt_font_size": enemy_prompt_font_size,
		"pulse_scale_amount": enemy_pulse_scale_amount,
	}

func get_prompt_style(category: String = "interactable") -> Dictionary:
	_ensure_defaults()
	if category == "enemy":
		return _get_enemy_style()
	return _get_interactable_style()

# -----------------------------------------------------------------------------
# Editor Live Preview (Two Categories Side-by-Side in Rows)
# -----------------------------------------------------------------------------
func _draw_editor_preview() -> void:
	var vp_size: Vector2 = size if size.x > 10.0 and size.y > 10.0 else Vector2(1280.0, 720.0)
	var center: Vector2 = vp_size * 0.5
	var col_spacing: float = 130.0
	var row_offset: float = 54.0

	var interact_style := _get_interactable_style()
	var enemy_style := _get_enemy_style()
	var label_font: Font = DEFAULT_FONT if DEFAULT_FONT else ThemeDB.fallback_font

	var top_y: float = center.y - row_offset
	var bot_y: float = center.y + row_offset

	# Row headers
	_draw_preview_label(Vector2(center.x, top_y - 36.0), "INTERACTABLES / NON-COMBAT", label_font, 14, interactable_ring_color)
	_draw_preview_label(Vector2(center.x, bot_y - 36.0), "ENEMIES / COMBAT", label_font, 14, enemy_ring_color)

	# Top Row: Interactables / Non-Combat
	var i_distant := Vector2(center.x - col_spacing, top_y)
	var i_inrange := Vector2(center.x, top_y)
	var i_edge := Vector2(center.x + col_spacing, top_y)

	_draw_interactive_circle(i_distant, 0.0, 1.0, interactable_prompt_key, interact_style, _interactable_pulse_time)
	_draw_interactive_circle(i_inrange, 1.0, 1.0, interactable_prompt_key, interact_style, _interactable_pulse_time)
	_draw_edge_pip(i_edge, 0.0, 1.0, 24.0, interact_style)

	_draw_preview_label(i_distant + Vector2(0.0, interactable_in_range_radius + 18.0), "Distant Pip", label_font, 12, Color(1, 1, 1, 0.9))
	_draw_preview_label(i_inrange + Vector2(0.0, interactable_in_range_radius + 18.0), "In-Range (" + interactable_prompt_key + ")", label_font, 12, Color(1, 1, 1, 0.9))
	_draw_preview_label(i_edge + Vector2(0.0, interactable_in_range_radius + 18.0), "Off-Screen", label_font, 12, Color(1, 1, 1, 0.9))

	# Bottom Row: Enemies / Combat
	var e_distant := Vector2(center.x - col_spacing * 0.5, bot_y)
	var e_inrange := Vector2(center.x + col_spacing * 0.5, bot_y)

	_draw_interactive_circle(e_distant, 0.0, 1.0, enemy_prompt_key, enemy_style, _enemy_pulse_time)
	_draw_interactive_circle(e_inrange, 1.0, 1.0, enemy_prompt_key, enemy_style, _enemy_pulse_time)

	_draw_preview_label(e_distant + Vector2(0.0, enemy_in_range_radius + 18.0), "Stunned Pip", label_font, 12, Color(1, 1, 1, 0.9))
	_draw_preview_label(e_inrange + Vector2(0.0, enemy_in_range_radius + 18.0), "Takedown (" + enemy_prompt_key + ")", label_font, 12, Color(1, 1, 1, 0.9))

func _draw_preview_label(center_pos: Vector2, text: String, font: Font, font_size: int, color: Color) -> void:
	var sz: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var pos: Vector2 = center_pos + Vector2(-sz.x * 0.5, sz.y * 0.35)
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(0, 0, 0, 0.85))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, color)

# -----------------------------------------------------------------------------
# Category 1 Runtime: Merchant / Non-Combat Interactable Point & Compass
# -----------------------------------------------------------------------------
func _draw_merchant_point(cam: Camera3D, player: Node3D, gm: Node, vp_rect: Rect2, delta: float) -> void:
	var is_quest_active: bool = false
	if gm and "game_phase" in gm:
		# GamePhase: 0 = FIRST_WAVE, 1 = MEET_MERCHANT, 2 = FINAL_WAVE
		is_quest_active = (int(gm.game_phase) == 1)

	var merchant: Node3D = get_tree().get_first_node_in_group("merchant") as Node3D if get_tree() else null
	if not is_quest_active or not merchant or not is_instance_valid(merchant):
		_merchant_alpha = move_toward(_merchant_alpha, 0.0, delta * interactable_fade_speed)
		return

	# While overshoot pop-out is playing for this merchant, do not revert to Pip
	if _active_pop_out_ids.has(merchant.get_instance_id()):
		_merchant_alpha = 0.0
		_merchant_in_range_t = 0.0
		return

	# If currently inside shop menu or dialogue, smoothly fade out
	var is_in_shop: bool = false
	if "is_in_interaction" in merchant and merchant.is_in_interaction:
		is_in_shop = true
	if player and "is_in_shop" in player and player.is_in_shop:
		is_in_shop = true

	var target_alpha: float = 0.0 if is_in_shop else 1.0
	_merchant_alpha = move_toward(_merchant_alpha, target_alpha, delta * interactable_fade_speed)
	if _merchant_alpha <= 0.001:
		return

	# Authoritative check: Player is in interactable range if and only if
	# the merchant interaction system confirms player is facing the counter and in range.
	var is_in_interact_range: bool = false
	if player and "nearby_merchant" in player and is_instance_valid(player.nearby_merchant):
		if player.nearby_merchant == merchant and ("is_in_shop" not in player or not player.is_in_shop):
			is_in_interact_range = true
	elif "is_player_in_range" in merchant and merchant.is_player_in_range:
		if not is_in_shop:
			is_in_interact_range = true

	var target_in_range: float = 1.0 if is_in_interact_range else 0.0
	_merchant_in_range_t = move_toward(_merchant_in_range_t, target_in_range, delta * interactable_transition_speed)

	# 3D world target position: directly above the counter interaction point
	var interact_pos: Vector3 = merchant.global_position + Vector3(0.0, 1.0, 0.85)
	if merchant.has_method("_get_interaction_point"):
		interact_pos = merchant._get_interaction_point()
	elif merchant.has_node("ShopTriggerArea"):
		interact_pos = merchant.get_node("ShopTriggerArea").global_position

	var player_pos: Vector3 = player.global_position if player else cam.global_position
	var dist_to_player: float = player_pos.distance_to(interact_pos)

	var world_target: Vector3 = interact_pos + Vector3(0.0, interactable_height_offset, 0.0)
	var is_behind: bool = cam.is_position_behind(world_target)
	var screen_pos: Vector2 = cam.unproject_position(world_target)

	var center: Vector2 = vp_rect.size * 0.5
	var margin: float = interactable_screen_edge_padding
	var min_x = margin
	var max_x = vp_rect.size.x - margin
	var min_y = margin
	var max_y = vp_rect.size.y - margin

	var style := _get_interactable_style()
	var is_off_screen: bool = is_behind or screen_pos.x < min_x or screen_pos.x > max_x or screen_pos.y < min_y or screen_pos.y > max_y

	if is_off_screen:
		var dir_from_center: Vector2
		if is_behind:
			dir_from_center = (center - screen_pos)
			if dir_from_center.length_squared() < 0.001:
				dir_from_center = Vector2.DOWN
			else:
				dir_from_center = dir_from_center.normalized()
		else:
			dir_from_center = (screen_pos - center).normalized()

		var edge_pos = _intersect_rect(center, dir_from_center, min_x, min_y, max_x, max_y)
		var angle = dir_from_center.angle()
		_last_merchant_screen_pos = edge_pos
		_has_last_merchant_screen_pos = true
		_draw_edge_pip(edge_pos, angle, _merchant_alpha, dist_to_player, style)
	else:
		_last_merchant_screen_pos = screen_pos
		_has_last_merchant_screen_pos = true
		_draw_interactive_circle(screen_pos, _merchant_in_range_t, _merchant_alpha, interactable_prompt_key, style, _interactable_pulse_time)

# -----------------------------------------------------------------------------
# Category 2 Runtime: Enemies / Combat Interaction Points
# -----------------------------------------------------------------------------
func _draw_takedown_points(cam: Camera3D, player: Node3D, delta: float) -> void:
	if not get_tree():
		return

	var enemies = get_tree().get_nodes_in_group("enemies")
	var player_pos: Vector3 = player.global_position if player else cam.global_position
	var current_frame_ids: Dictionary = {}
	var style := _get_enemy_style()
	var vp_rect: Rect2 = get_viewport_rect()

	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if "is_defeated" in enemy and enemy.is_defeated:
			continue
		if "is_targeted_for_takedown" in enemy and enemy.is_targeted_for_takedown:
			_enemy_states.erase(enemy.get_instance_id())
			continue
		if not enemy.has_method("is_takedownable") or not enemy.is_takedownable():
			continue

		var iid = enemy.get_instance_id()
		if _active_pop_out_ids.has(iid):
			_enemy_states.erase(iid)
			continue
		current_frame_ids[iid] = true

		if not _enemy_states.has(iid):
			_enemy_states[iid] = { "alpha": 0.0, "in_range_t": 0.0 }
		var state: Dictionary = _enemy_states[iid]

		var enemy_pos = enemy.global_position
		var dist_to_player = player_pos.distance_to(enemy_pos)
		if dist_to_player > enemy_max_distance:
			state["alpha"] = move_toward(state["alpha"], 0.0, delta * enemy_fade_speed)
			continue

		# Authoritative check: Player can execute takedown on this enemy if and only if
		# player.is_near_stunt is true and this enemy is in near_enemy_list
		var is_in_range: bool = false
		if player and "is_near_stunt" in player and player.is_near_stunt:
			var near_list: Array = player.near_enemy_list if ("near_enemy_list" in player and player.near_enemy_list != null) else []
			if near_list.has(enemy):
				is_in_range = true

		var target_in_range: float = 1.0 if is_in_range else 0.0
		state["in_range_t"] = move_toward(state["in_range_t"], target_in_range, delta * enemy_transition_speed)
		state["alpha"] = move_toward(state["alpha"], 1.0, delta * enemy_fade_speed)

		if state["alpha"] <= 0.001:
			continue

		# 3D world target: follow the animated head bone DEF-spine.006 so the pip moves with stagger/kneel animations
		var world_target: Vector3 = enemy_pos + Vector3(0.0, 1.7, 0.0)
		if enemy.has_method("get_head_position"):
			var head_p: Vector3 = enemy.get_head_position()
			if head_p.distance_squared_to(enemy_pos) > 0.05:
				world_target = head_p + Vector3(0.0, enemy_height_offset, 0.0)

		if cam.is_position_behind(world_target):
			continue

		var screen_pos: Vector2 = cam.unproject_position(world_target)
		if not vp_rect.has_point(screen_pos):
			continue

		state["last_screen_pos"] = screen_pos
		state["has_screen_pos"] = true
		_draw_interactive_circle(screen_pos, state["in_range_t"], state["alpha"], enemy_prompt_key, style, _enemy_pulse_time)

	# Clean up removed or recovered enemy states
	var to_erase: Array = []
	for iid in _enemy_states.keys():
		if not current_frame_ids.has(iid):
			var state: Dictionary = _enemy_states[iid]
			state["alpha"] = move_toward(state["alpha"], 0.0, delta * enemy_fade_speed)
			if state["alpha"] <= 0.001:
				to_erase.append(iid)
	for iid in to_erase:
		_enemy_states.erase(iid)

# -----------------------------------------------------------------------------
# Overshoot Pop-Out Confirmation Pass
# -----------------------------------------------------------------------------
func _draw_pop_out_animations(cam: Camera3D, vp_rect: Rect2, delta: float) -> void:
	if _pop_out_anims.is_empty():
		return

	var interact_style := _get_interactable_style()
	var enemy_style := _get_enemy_style()

	for i in range(_pop_out_anims.size() - 1, -1, -1):
		var anim: Dictionary = _pop_out_anims[i]
		anim["elapsed"] = float(anim["elapsed"]) + delta
		var p: float = float(anim["elapsed"]) / float(anim["duration"])
		if p >= 1.0:
			var finished_id: int = anim["id"]
			var rem: int = int(_active_pop_out_ids.get(finished_id, 1)) - 1
			if rem <= 0:
				_active_pop_out_ids.erase(finished_id)
			else:
				_active_pop_out_ids[finished_id] = rem
			_pop_out_anims.remove_at(i)
			continue

		# Use snapshotted screen_pos from trigger frame so the pop-out expands cleanly in place
		# without drifting during Takedown / Shop camera sweeps
		var screen_pos: Vector2
		if anim.get("has_screen_pos", false):
			screen_pos = anim["screen_pos"]
		else:
			var world_pos: Vector3 = anim["world_pos"]
			if cam.is_position_behind(world_pos):
				continue
			screen_pos = cam.unproject_position(world_pos)
			anim["screen_pos"] = screen_pos
			anim["has_screen_pos"] = true
		if not vp_rect.has_point(screen_pos):
			continue

		var overshoot: float = float(anim["overshoot"])
		var scale_mult: float
		var alpha: float
		if p < 0.35:
			# Phase 1: snappy ease-out overshoot (1.0 -> overshoot)
			var t: float = p / 0.35
			var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
			scale_mult = lerpf(1.0, overshoot, ease_out)
			alpha = 1.0
		else:
			# Phase 2: crisp ease-in pop-out (overshoot -> 0.0) with alpha fade
			var t: float = (p - 0.35) / 0.65
			var ease_in: float = t * t
			scale_mult = lerpf(overshoot, 0.0, ease_in)
			alpha = clampf(1.0 - ease_in, 0.0, 1.0)

		var style: Dictionary = interact_style if anim["category"] == "merchant" else enemy_style
		var pulse_t: float = _interactable_pulse_time if anim["category"] == "merchant" else _enemy_pulse_time

		# Subtle expanding confirmation shock-ring
		var ring_radius: float = float(style["in_range_radius"]) * lerpf(1.0, overshoot * 1.35, 1.0 - pow(1.0 - p, 2.0))
		var shock_col: Color = style["ring_color"]
		shock_col.a *= (1.0 - p) * 0.65
		draw_arc(screen_pos, ring_radius, 0, TAU, 36, shock_col, maxf(1.0, float(style["in_range_ring_width"]) * (1.0 - p * 0.6)), true)

		# Draw the locked in-range prompt badge (in_range_t = 1.0) with overshoot scale
		if scale_mult > 0.05 and alpha > 0.01:
			_draw_interactive_circle(screen_pos, 1.0, alpha, anim["prompt_key"], style, pulse_t, scale_mult)

# -----------------------------------------------------------------------------
# Drawing Helpers: Procedural AAA Point & Prompt
# -----------------------------------------------------------------------------
func _draw_interactive_circle(pos: Vector2, in_range_t: float, alpha: float, prompt_key: String, style: Dictionary, pulse_time: float, scale_mult: float = 1.0) -> void:
	var pulse: float = sin(pulse_time) * 0.5 + 0.5
	var pulse_amt: float = style["pulse_scale_amount"]
	var subtle_breathing: float = lerpf(1.0 - pulse_amt, 1.0 + pulse_amt, pulse)

	var d_radius: float = style["distant_ring_radius"]
	var d_width: float = style["distant_ring_width"]
	var r_radius: float = style["in_range_radius"]
	var r_width: float = style["in_range_ring_width"]

	var current_radius: float = lerpf(d_radius * subtle_breathing, r_radius, in_range_t)
	var final_alpha: float = alpha * lerpf(0.75, 1.0, in_range_t)

	var ring_color: Color = style["ring_color"]
	var core_color: Color = style["core_dot_color"]
	var shadow_col: Color = style["shadow_color"]
	ring_color.a *= final_alpha
	core_color.a *= final_alpha
	shadow_col.a *= final_alpha

	# Apply native GPU Canvas transform centered at `pos` so every element scales from exact center
	draw_set_transform(pos, 0.0, Vector2(scale_mult, scale_mult))

	# 1. Soft contrast shadow behind the ring
	draw_arc(Vector2(0.0, 1.5), current_radius + 1.0, 0, TAU, 32, shadow_col, lerpf(d_width, r_width, in_range_t) + 1.2, true)

	if in_range_t > 0.05:
		# 2. In-range state: Translucent dark inner backing
		var bg_col: Color = style["inner_bg_color"]
		bg_col.a *= in_range_t * final_alpha
		draw_circle(Vector2.ZERO, current_radius, bg_col)

		# Outer glowing ring
		var border_w: float = lerpf(d_width, r_width, in_range_t)
		draw_arc(Vector2.ZERO, current_radius, 0, TAU, 36, ring_color, border_w, true)

		# Action Prompt Button Keycap Letter (e.g. "F" or "E") centered geometrically around Vector2.ZERO
		# Thai fonts (iannnnn-DOG-Bold) have tall upper-vowel ascent headroom, so 0.34 * ascent aligns cap-height cleanly
		var font: Font = style["prompt_font"]
		var font_size: int = int(style["prompt_font_size"])
		var str_size: Vector2 = font.get_string_size(prompt_key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var ascent: float = font.get_ascent(font_size)
		var text_pos: Vector2 = Vector2(-str_size.x * 0.5, ascent * 0.34)

		var text_shadow_col := Color(0, 0, 0, in_range_t * final_alpha * 0.9)
		draw_string(font, text_pos + Vector2(1, 1), prompt_key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_shadow_col)

		var letter_col: Color = style["key_text_color"]
		letter_col.a *= in_range_t * final_alpha
		draw_string(font, text_pos, prompt_key, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, letter_col)
	else:
		# 3. Distant state: Minimalist circular ring + solid inner core dot
		draw_arc(Vector2.ZERO, current_radius, 0, TAU, 28, ring_color, d_width, true)
		draw_circle(Vector2.ZERO, style["distant_core_radius"], core_color)

	# Reset Canvas transform so subsequent draw calls remain in viewport space
	draw_set_transform(Vector2.ZERO)

# -----------------------------------------------------------------------------
# Off-Screen Edge Pip & Compass Chevron (Interactables / Non-Combat)
# -----------------------------------------------------------------------------
func _draw_edge_pip(pos: Vector2, angle: float, alpha: float, dist_meters: float, style: Dictionary) -> void:
	var pulse: float = sin(_interactable_pulse_time * 1.2) * 0.5 + 0.5
	var pulse_amt: float = style["pulse_scale_amount"]
	var pip_radius: float = style["distant_ring_radius"] * lerpf(1.0 - pulse_amt, 1.0 + pulse_amt, pulse)

	var ring_col: Color = style["ring_color"]
	var core_col: Color = style["core_dot_color"]
	var shadow_col: Color = style["shadow_color"]
	var bg_col: Color = style["inner_bg_color"]
	ring_col.a *= alpha * 0.9
	core_col.a *= alpha * 0.95
	shadow_col.a *= alpha
	bg_col.a *= alpha * 0.8

	draw_circle(pos + Vector2(0, 1.5), pip_radius + 2.0, shadow_col)
	draw_circle(pos, pip_radius, bg_col)
	draw_arc(pos, pip_radius, 0, TAU, 24, ring_col, style["distant_ring_width"] + 0.2, true)
	draw_circle(pos, style["distant_core_radius"], core_col)

	# Directional Chevron Arrow pointing off-screen toward target
	var chevron_dist: float = pip_radius + 9.0
	var forward: Vector2 = Vector2.from_angle(angle)
	var right: Vector2 = Vector2(-forward.y, forward.x)
	var tip: Vector2 = pos + forward * (chevron_dist + 4.0)
	var left_wing: Vector2 = pos + forward * (chevron_dist - 3.0) + right * 5.0
	var right_wing: Vector2 = pos + forward * (chevron_dist - 3.0) - right * 5.0

	var pts: PackedVector2Array = [tip, left_wing, pos + forward * (chevron_dist - 1.0), right_wing]
	draw_colored_polygon(pts, ring_col)

	# Optional clean distance readout next to edge marker
	if interactable_show_edge_distance and dist_meters > 3.0:
		var font: Font = style["prompt_font"]
		var dist_str: String = "%dm" % int(dist_meters)
		var str_sz: Vector2 = font.get_string_size(dist_str, HORIZONTAL_ALIGNMENT_CENTER, -1, interactable_distance_font_size)
		var offset_dir: Vector2 = -forward
		var text_center: Vector2 = pos + offset_dir * (pip_radius + 12.0)
		var text_pos: Vector2 = text_center + Vector2(-str_sz.x * 0.5, str_sz.y * 0.35)
		draw_string(font, text_pos + Vector2(1, 1), dist_str, HORIZONTAL_ALIGNMENT_CENTER, -1, interactable_distance_font_size, shadow_col)
		draw_string(font, text_pos, dist_str, HORIZONTAL_ALIGNMENT_CENTER, -1, interactable_distance_font_size, core_col)

# -----------------------------------------------------------------------------
# Ray-AABB Screen Edge Intersection
# -----------------------------------------------------------------------------
func _intersect_rect(origin: Vector2, dir: Vector2, min_x: float, min_y: float, max_x: float, max_y: float) -> Vector2:
	var t_min: float = 0.0
	var t_max: float = 1e6

	if abs(dir.x) > 0.0001:
		var tx1 = (min_x - origin.x) / dir.x
		var tx2 = (max_x - origin.x) / dir.x
		var t_enter = minf(tx1, tx2)
		var t_exit = maxf(tx1, tx2)
		if t_enter > t_min: t_min = t_enter
		if t_exit < t_max: t_max = t_exit

	if abs(dir.y) > 0.0001:
		var ty1 = (min_y - origin.y) / dir.y
		var ty2 = (max_y - origin.y) / dir.y
		var t_enter = minf(ty1, ty2)
		var t_exit = maxf(ty1, ty2)
		if t_enter > t_min: t_min = t_enter
		if t_exit < t_max: t_max = t_exit

	var t = t_max if t_max > 0.0 else t_min
	return origin + dir * t
