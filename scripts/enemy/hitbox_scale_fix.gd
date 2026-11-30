## Keeps hitbox Area3D at uniform orthonormalized scale (1,1,1) using top_level=true
## so BoneAttachment3D parents with non-uniform Blender armature export scale do not
## trigger Jolt Physics shape-rebuild errors.
extends Area3D

var _last_synced_origin: Vector3 = Vector3(INF, INF, INF)
var _last_synced_z: Vector3 = Vector3.ZERO
var _last_synced_y: Vector3 = Vector3.ZERO
var _was_active: bool = false
var _sync_interval: int = 1
var _sync_tick_counter: int = 0
var _initial_local_transform: Transform3D = Transform3D.IDENTITY
var _uniform_local_scale: float = 1.0
var _has_cached_local_transform: bool = false

func _cache_initial_local_transform() -> void:
	if _has_cached_local_transform:
		return
	_has_cached_local_transform = true
	if top_level:
		return
	_initial_local_transform = transform
	var s := _initial_local_transform.basis.get_scale()
	if absf(s.x - s.y) < 0.01 and absf(s.y - s.z) < 0.01 and absf(s.x - 1.0) > 0.001:
		_uniform_local_scale = s.x
	if _initial_local_transform.basis.determinant() != 0.0:
		_initial_local_transform.basis = _initial_local_transform.basis.orthonormalized()

func _ready() -> void:
	_cache_initial_local_transform()
	top_level = true
	_sync_tick_counter = randi() % 8
	_sanitize_scale(true)

func set_lod_sync(interval: int) -> void:
	_sync_interval = maxi(interval, 1)
	if _sync_interval == 1 and (monitoring or monitorable):
		_sanitize_scale(true)

func _physics_process(_delta: float) -> void:
	if not monitoring and not monitorable:
		_was_active = false
		return
	if _sync_interval > 1 and _was_active:
		_sync_tick_counter += 1
		if (_sync_tick_counter % _sync_interval) != 0:
			return
	_sanitize_scale(not _was_active)
	_was_active = true

func _sanitize_scale(force: bool = false) -> void:
	if not is_inside_tree():
		return
	_cache_initial_local_transform()
	if not top_level:
		top_level = true
	var p := get_parent() as Node3D
	var t: Transform3D = (p.global_transform * _initial_local_transform) if p else global_transform
	if t.basis.determinant() != 0.0:
		t.basis = t.basis.orthonormalized()
	var unit_z: Vector3 = t.basis.z
	var unit_y: Vector3 = t.basis.y
	if not force and _last_synced_origin.x != INF:
		if t.origin.distance_squared_to(_last_synced_origin) < 0.000004 \
				and unit_z.dot(_last_synced_z) > 0.9999 \
				and unit_y.dot(_last_synced_y) > 0.9999:
			return
	_last_synced_origin = t.origin
	_last_synced_z = unit_z
	_last_synced_y = unit_y
	if not is_equal_approx(_uniform_local_scale, 1.0):
		t.basis = t.basis.scaled(Vector3.ONE * _uniform_local_scale)
	global_transform = t
