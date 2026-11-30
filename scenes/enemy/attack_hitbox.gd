# AttackHitbox.gd
class_name AttackHitbox
extends Area3D

var attack_type: String = "attack"  # "attack" or "grab"
var _last_synced_origin: Vector3 = Vector3(INF, INF, INF)
var _last_synced_z: Vector3 = Vector3.ZERO
var _last_synced_y: Vector3 = Vector3.ZERO
var _was_active: bool = false

func _ready() -> void:
	top_level = true
	_sanitize_scale(true)

func _physics_process(_delta: float) -> void:
	if not monitoring and not monitorable:
		_was_active = false
		return
	_sanitize_scale(not _was_active)
	_was_active = true

func _sanitize_scale(force: bool = false) -> void:
	if not is_inside_tree():
		return
	if not top_level:
		top_level = true
	var p := get_parent() as Node3D
	var t: Transform3D = p.global_transform if p else global_transform
	t.basis = t.basis.orthonormalized()
	if not force and _last_synced_origin.x != INF:
		if t.origin.distance_squared_to(_last_synced_origin) < 0.000004 \
				and t.basis.z.dot(_last_synced_z) > 0.9999 \
				and t.basis.y.dot(_last_synced_y) > 0.9999:
			return
	_last_synced_origin = t.origin
	_last_synced_z = t.basis.z
	_last_synced_y = t.basis.y
	global_transform = t
