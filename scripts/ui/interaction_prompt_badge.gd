@tool
class_name InteractionPromptBadge
extends Control

## Reusable UI badge rendering a key prompt in the exact procedural style of
## InteractionPointHUD (circle for single keys, matching pill for wider keys).

enum StylePreset {
	INTERACTABLE = 0,
	ENEMY = 1,
	CUSTOM = 2,
}

const DEFAULT_FONT: Font = preload("res://scenes/font/iannnnn-DOG-Bold.ttf")

@export var prompt_key: String = "E":
	set(v):
		prompt_key = v
		update_minimum_size()
		queue_redraw()

@export var style_preset: StylePreset = StylePreset.INTERACTABLE:
	set(v):
		style_preset = v
		update_minimum_size()
		queue_redraw()

@export var sync_with_interaction_hud: bool = true:
	set(v):
		sync_with_interaction_hud = v
		queue_redraw()

@export_group("Geometry & Typography")
@export_range(8.0, 32.0, 0.5) var badge_radius: float = 14.0:
	set(v):
		badge_radius = maxf(6.0, v)
		update_minimum_size()
		queue_redraw()

@export_range(0.5, 6.0, 0.1) var ring_width: float = 2.2:
	set(v):
		ring_width = maxf(0.5, v)
		update_minimum_size()
		queue_redraw()

@export var prompt_font: Font = DEFAULT_FONT:
	set(v):
		prompt_font = v
		update_minimum_size()
		queue_redraw()

@export_range(8, 36, 1) var font_size: int = 15:
	set(v):
		font_size = maxi(6, v)
		update_minimum_size()
		queue_redraw()

@export_range(2.0, 20.0, 0.5) var pill_horizontal_padding: float = 8.0:
	set(v):
		pill_horizontal_padding = maxf(2.0, v)
		update_minimum_size()
		queue_redraw()

@export_group("Custom Colors")
@export var custom_ring_color: Color = Color(1.0, 1.0, 1.0, 0.84313726):
	set(v):
		custom_ring_color = v
		queue_redraw()

@export var custom_inner_bg_color: Color = Color(1.0, 0.7840231, 0.22378641, 0.84313726):
	set(v):
		custom_inner_bg_color = v
		queue_redraw()

@export var custom_shadow_color: Color = Color(0.0, 0.057590723, 0.23036289, 0.5882353):
	set(v):
		custom_shadow_color = v
		queue_redraw()

@export var custom_key_text_color: Color = Color.WHITE:
	set(v):
		custom_key_text_color = v
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	update_minimum_size()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_RESIZED:
		queue_redraw()

func _get_minimum_size() -> Vector2:
	return measure_prompt_badge_size(prompt_key, _resolve_style(), pill_horizontal_padding)

func _resolve_style() -> Dictionary:
	var font_to_use: Font = prompt_font if prompt_font else DEFAULT_FONT
	var ring_col: Color
	var bg_col: Color
	var shadow_col: Color
	var text_col: Color

	if style_preset == StylePreset.ENEMY:
		ring_col = Color(1.0, 1.0, 1.0, 0.84313726)
		bg_col = Color(1.0, 0.3019608, 0.50980395, 0.84313726)
		shadow_col = Color(0.0, 0.057590723, 0.23036289, 0.5882353)
		text_col = Color.WHITE
	elif style_preset == StylePreset.CUSTOM:
		ring_col = custom_ring_color
		bg_col = custom_inner_bg_color
		shadow_col = custom_shadow_color
		text_col = custom_key_text_color
	else:
		ring_col = Color(1.0, 1.0, 1.0, 0.84313726)
		bg_col = Color(1.0, 0.7840231, 0.22378641, 0.84313726)
		shadow_col = Color(0.0, 0.057590723, 0.23036289, 0.5882353)
		text_col = Color.WHITE

	if sync_with_interaction_hud and style_preset != StylePreset.CUSTOM and not Engine.is_editor_hint() and is_inside_tree():
		var tree := get_tree()
		var hud: Node = tree.get_first_node_in_group("interaction_point_hud") if tree else null
		if not hud and tree and tree.current_scene:
			hud = tree.current_scene.find_child("InteractionPointHUD", true, false)
		if hud and is_instance_valid(hud):
			var category := "enemy" if style_preset == StylePreset.ENEMY else "interactable"
			if hud.has_method("get_prompt_style"):
				var hud_style: Dictionary = hud.get_prompt_style(category)
				ring_col = hud_style.get("ring_color", ring_col)
				bg_col = hud_style.get("inner_bg_color", bg_col)
				shadow_col = hud_style.get("shadow_color", shadow_col)
				text_col = hud_style.get("key_text_color", text_col)
				var hud_font := hud_style.get("prompt_font") as Font
				if hud_font:
					font_to_use = hud_font
			else:
				var prefix := "enemy_" if style_preset == StylePreset.ENEMY else "interactable_"
				if hud.get(prefix + "ring_color") is Color:
					ring_col = hud.get(prefix + "ring_color")
				if hud.get(prefix + "inner_bg_color") is Color:
					bg_col = hud.get(prefix + "inner_bg_color")
				if hud.get(prefix + "shadow_color") is Color:
					shadow_col = hud.get(prefix + "shadow_color")
				if hud.get(prefix + "key_text_color") is Color:
					text_col = hud.get(prefix + "key_text_color")
				if hud.get(prefix + "prompt_font") is Font:
					font_to_use = hud.get(prefix + "prompt_font")

	return {
		"ring_color": ring_col,
		"inner_bg_color": bg_col,
		"shadow_color": shadow_col,
		"key_text_color": text_col,
		"in_range_radius": badge_radius,
		"in_range_ring_width": ring_width,
		"prompt_font": font_to_use,
		"prompt_font_size": font_size,
	}

func _draw() -> void:
	var center := size * 0.5
	if center.x <= 0.0 or center.y <= 0.0:
		center = _get_minimum_size() * 0.5
	draw_prompt_badge(self, center, prompt_key, _resolve_style(), 1.0, 1.0, pill_horizontal_padding)

static func measure_prompt_badge_size(key_text: String, style: Dictionary, pill_padding: float = 8.0) -> Vector2:
	var radius: float = maxf(4.0, float(style.get("in_range_radius", 16.0)))
	var ring_w: float = maxf(0.5, float(style.get("in_range_ring_width", 2.4)))
	var font: Font = style.get("prompt_font") as Font
	if not font:
		font = DEFAULT_FONT if DEFAULT_FONT else ThemeDB.fallback_font
	var f_size: int = maxi(6, int(style.get("prompt_font_size", 16)))
	var str_size: Vector2 = font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size)
	var min_diam: float = radius * 2.0
	var width: float = maxf(min_diam, str_size.x + pill_padding * 2.0)
	var margin: float = ring_w + 4.0
	return Vector2(ceilf(width + margin), ceilf(min_diam + margin))

static func _build_capsule_points(radius: float, half_straight: float, y_offset: float = 0.0, arc_steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize((arc_steps + 1) * 2)
	var idx := 0
	for i in range(arc_steps + 1):
		var a := PI * 0.5 + PI * (float(i) / float(arc_steps))
		pts[idx] = Vector2(-half_straight + cos(a) * radius, y_offset + sin(a) * radius)
		idx += 1
	for i in range(arc_steps + 1):
		var a := -PI * 0.5 + PI * (float(i) / float(arc_steps))
		pts[idx] = Vector2(half_straight + cos(a) * radius, y_offset + sin(a) * radius)
		idx += 1
	return pts

static func draw_prompt_badge(canvas: CanvasItem, center: Vector2, key_text: String, style: Dictionary, alpha: float = 1.0, scale_mult: float = 1.0, pill_padding: float = 8.0) -> void:
	if not canvas or alpha <= 0.001 or scale_mult <= 0.01:
		return
	var radius: float = maxf(4.0, float(style.get("in_range_radius", 16.0)))
	var ring_w: float = maxf(0.5, float(style.get("in_range_ring_width", 2.4)))
	var font: Font = style.get("prompt_font") as Font
	if not font:
		font = DEFAULT_FONT if DEFAULT_FONT else ThemeDB.fallback_font
	var f_size: int = maxi(6, int(style.get("prompt_font_size", 16)))

	var ring_color: Color = style.get("ring_color", Color(1.0, 1.0, 1.0, 0.84))
	var bg_col: Color = style.get("inner_bg_color", Color(1.0, 0.784, 0.224, 0.84))
	var shadow_col: Color = style.get("shadow_color", Color(0.0, 0.058, 0.23, 0.59))
	var letter_col: Color = style.get("key_text_color", Color.WHITE)
	ring_color.a *= alpha
	bg_col.a *= alpha
	shadow_col.a *= alpha
	letter_col.a *= alpha

	var str_size: Vector2 = font.get_string_size(key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size)
	var ascent: float = font.get_ascent(f_size)
	var pill_width: float = maxf(radius * 2.0, str_size.x + pill_padding * 2.0)

	canvas.draw_set_transform(center, 0.0, Vector2(scale_mult, scale_mult))

	if pill_width <= radius * 2.0 + 1.0:
		canvas.draw_arc(Vector2(0.0, 1.5), radius + 1.0, 0, TAU, 32, shadow_col, ring_w + 1.2, true)
		canvas.draw_circle(Vector2.ZERO, radius, bg_col)
		canvas.draw_arc(Vector2.ZERO, radius, 0, TAU, 36, ring_color, ring_w, true)
	else:
		var half_straight: float = (pill_width - radius * 2.0) * 0.5
		var shadow_pts := _build_capsule_points(radius + 1.0, half_straight, 1.5)
		shadow_pts.append(shadow_pts[0])
		canvas.draw_polyline(shadow_pts, shadow_col, ring_w + 1.2, true)

		var fill_pts := _build_capsule_points(radius, half_straight, 0.0)
		canvas.draw_colored_polygon(fill_pts, bg_col)
		var ring_pts := PackedVector2Array(fill_pts)
		ring_pts.append(fill_pts[0])
		canvas.draw_polyline(ring_pts, ring_color, ring_w, true)

	var text_pos: Vector2 = Vector2(-str_size.x * 0.5, ascent * 0.34)
	var text_shadow_col := Color(0, 0, 0, alpha * 0.9)
	canvas.draw_string(font, text_pos + Vector2(1, 1), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size, text_shadow_col)
	canvas.draw_string(font, text_pos, key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, f_size, letter_col)

	canvas.draw_set_transform(Vector2.ZERO)
