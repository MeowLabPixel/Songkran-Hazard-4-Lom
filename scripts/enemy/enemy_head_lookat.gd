extends SkeletonModifier3D
class_name EnemyHeadLookAt

var enemy: CharacterBody3D
var player: Node3D
@export var head_bone_name: String = "DEF-spine.006"
@export var max_angle_deg: float = 65.0
@export var tracking_speed: float = 5.0

var current_yaw: float = 0.0
var current_pitch: float = 0.0
var _cached_skeleton: Skeleton3D = null
var _head_bone_idx: int = -1
var _parent_bone_idx: int = -1
var _cached_player_head: Node3D = null
var _player_head_resolved: bool = false

func _process_modification() -> void:
	if not enemy or not enemy.is_inside_tree(): return
	var skeleton: Skeleton3D = get_skeleton()
	if not skeleton: return

	if skeleton != _cached_skeleton:
		_cached_skeleton = skeleton
		_head_bone_idx = skeleton.find_bone(head_bone_name)
		_parent_bone_idx = skeleton.get_bone_parent(_head_bone_idx) if _head_bone_idx != -1 else -1
	if _head_bone_idx == -1: return
	
	if not player or not player.is_inside_tree():
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player = players[0]
			_cached_player_head = player.get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/Head") as Node3D
			_player_head_resolved = true
		else:
			if absf(current_yaw) > 0.001 or absf(current_pitch) > 0.001:
				_relax_head()
			return
	elif not _player_head_resolved:
		_cached_player_head = player.get_node_or_null("Re4Lom Base Rig/rig/Skeleton3D/Head") as Node3D
		_player_head_resolved = true

	# Relax head tracking during quick turn back
	if enemy.state_machine and enemy.state_machine.current_state and enemy.state_machine.current_state.name == "StateTurnBack":
		if absf(current_yaw) > 0.001 or absf(current_pitch) > 0.001:
			_relax_head()
		return

	var dist_sq := enemy.global_position.distance_squared_to(player.global_position)
	var out_of_range := dist_sq > 225.0 or dist_sq < 0.09
	if out_of_range and absf(current_yaw) < 0.001 and absf(current_pitch) < 0.001:
		current_yaw = 0.0
		current_pitch = 0.0
		return

	var target_yaw: float = 0.0
	var target_pitch: float = 0.0
	if not out_of_range:
		var target_pos: Vector3
		if is_instance_valid(_cached_player_head):
			target_pos = _cached_player_head.global_position
		else:
			target_pos = player.global_position + Vector3(0, 3.0, 0)
		var my_head_pos = skeleton.to_global(skeleton.get_bone_global_pose(_head_bone_idx).origin)
		var dir_to_target = (target_pos - my_head_pos).normalized()
		
		var local_dir = enemy.global_transform.basis.inverse() * dir_to_target
		# local forward is -Z. Right is X. Up is Y.
		target_yaw = clampf(atan2(-local_dir.x, -local_dir.z), deg_to_rad(-max_angle_deg), deg_to_rad(max_angle_deg))
		# Invert the pitch calculation because this bone's positive X rotation bends it downward!
		var max_down = 5.0
		target_pitch = clampf(-asin(clampf(local_dir.y, -1.0, 1.0)), deg_to_rad(-max_angle_deg), deg_to_rad(max_down))
		
	var delta = get_process_delta_time()
	if delta <= 0.0: delta = 0.016
	
	current_yaw = lerp_angle(current_yaw, target_yaw, delta * tracking_speed)
	current_pitch = lerp_angle(current_pitch, target_pitch, delta * tracking_speed)
	
	var head_rot = Basis.from_euler(Vector3(current_pitch, current_yaw, 0.0))
	
	var pose = skeleton.get_bone_pose(_head_bone_idx)
	var local_rot_basis: Basis
	
	if _parent_bone_idx == -1:
		local_rot_basis = head_rot
	else:
		var p_pose = skeleton.get_bone_global_pose(_parent_bone_idx)
		local_rot_basis = p_pose.basis.inverse() * head_rot * p_pose.basis
		
	pose.basis = local_rot_basis * pose.basis
	skeleton.set_bone_pose(_head_bone_idx, pose)

func reset() -> void:
	current_yaw = 0.0
	current_pitch = 0.0

func _relax_head() -> void:
	current_yaw = lerp_angle(current_yaw, 0.0, 0.016 * tracking_speed)
	current_pitch = lerp_angle(current_pitch, 0.0, 0.016 * tracking_speed)
