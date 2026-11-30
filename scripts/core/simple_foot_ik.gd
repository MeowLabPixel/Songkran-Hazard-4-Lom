## SimpleFootIK: AAA-style Analytical Two-Bone Foot IK driven by 3-point native C++ RayCast3D probes.
## Collider-independent: computes stance lift in skeleton space and drops pelvis to the true sole-to-ground gap
## across Player, Anchalee, and all Zombie variants (including floating/offset colliders).
class_name SimpleFootIK
extends Node3D

@export var enable_foot_ik: bool = true
## When false, Foot IK places feet/legs without shifting the character's whole body/pelvis vertically.
@export var enable_pelvis_offset: bool = true
@export var max_step_up: float = 0.25
@export var max_step_down: float = 0.25
@export var max_pelvis_drop: float = 0.25
@export var probe_start_height: float = 0.60
@export var probe_length: float = 1.35
@export var foot_smooth_speed: float = 11.0
## Maximum vertical speed (m/s) for foot height transitions so curb/step/turn changes glide smoothly.
@export var foot_max_vertical_speed: float = 1.4
@export var pelvis_smooth_speed: float = 18.0
@export var influence_blend_speed: float = 14.0
@export var max_foot_tilt_deg: float = 30.0
@export var plant_deadzone: float = 0.03
@export var swing_lift_fade_start: float = 0.03
@export var swing_lift_fade_end: float = 0.18
## Small vertical cushion above exact mesh bottom to avoid skinning/mesh micro-clipping on roads/slopes.
@export var sole_padding: float = 0.004
@export_flags_3d_physics var floor_collision_mask: int = 1

@export_group("Knee & Stance Tuning")
## Blend weight pulling each leg's knee plane gently toward character-forward as a twist stabilizer.
@export_range(0.0, 1.0, 0.05) var knee_forward_stabilize: float = 0.35
## Pulls each knee's default forward offset toward the left/right average (set >0 on Player to bring back knee forward).
@export_range(0.0, 1.0, 0.05) var knee_symmetry_strength: float = 0.0
## Coordinated forward/backward knee bias (meters) between back & front legs, especially on step-ups.
@export var knee_counter_bias: float = 0.0
## Natural outward foot splay angle in degrees when planted.
@export var toe_out_deg: float = 5.0
## Extra outward foot splay in degrees as a foot steps up onto higher ground.
@export var step_up_toe_out_deg: float = 4.0
## Max yaw deviation (degrees) from the animated foot heading when following the knee plane and toe-out.
@export var max_foot_yaw_follow_deg: float = 18.0
## Anatomical ankle pitch limits relative to the post-IK shin.
@export var max_dorsiflex_deg: float = 38.0
@export var max_plantarflex_deg: float = 35.0
## Vertical pelvis bobbing while walking (scale and max bounce in meters; 0.025 = 2.5 cm).
@export_range(0.0, 2.0, 0.05) var walk_pelvis_bob_scale: float = 0.45
@export var walk_pelvis_bob_max: float = 0.025
## Height difference between toe and heel ray hits treated as a stair/curb step edge.
@export var step_edge_toe_diff: float = 0.06
## Gentle foot pitch angle (degrees) when only the front or back of the foot detects higher ground on a step/curb.
@export var step_edge_foot_tilt_deg: float = 16.0
## Soft-IK compression zone (meters) before full leg extension to eliminate knee-popping from breathing.
@export var knee_soft_extension_zone: float = 0.012
## Max downward foot pitch (degrees) when the knee is fully extended and the foot floats above lower ground.
@export var max_dangle_pitch_deg: float = 26.0
@export var debug_draw: bool = false

var _body: CharacterBody3D = null
var _skeleton: Skeleton3D = null
var _pelvis_node: Node3D = null

var _hip_l_idx: int = -1
var _knee_l_idx: int = -1
var _foot_l_idx: int = -1
var _toe_l_idx: int = -1
var _hip_r_idx: int = -1
var _knee_r_idx: int = -1
var _foot_r_idx: int = -1
var _toe_r_idx: int = -1

var _rest_foot_l_basis: Basis = Basis.IDENTITY
var _rest_foot_r_basis: Basis = Basis.IDENTITY
var _rest_toe_l_basis: Basis = Basis.IDENTITY
var _rest_toe_r_basis: Basis = Basis.IDENTITY

var _base_pelvis_node_y: float = 0.0
var _capsule_bottom_local_y: float = 0.0
var _sphere_collider_gap: float = 0.0
var _rest_hip_y_skel: float = 0.85
var _rest_leg_reach_skel: float = 0.82
var _rest_ankle_above_floor_skel: float = 0.06
var _heel_probe_back_skel: float = 0.049
var _toe_probe_fwd_skel: float = 0.21
var _toe_tip_fwd_skel: float = 0.26
var _lateral_probe_offset_skel: float = 0.055

var _left_probes: _FootProbes = null
var _right_probes: _FootProbes = null
var _ik_modifier: _AnalyticalFootIKModifier = null

var _ik_wanted: bool = true
var _current_influence: float = 0.0
var _ground_contact_weight: float = 1.0
var _left_contact_weight: float = 0.0
var _right_contact_weight: float = 0.0
var _pelvis_world_y: float = 0.0
var _left_sole_delta_y: float = 0.0
var _right_sole_delta_y: float = 0.0
var _left_ankle_delta_y: float = 0.06
var _right_ankle_delta_y: float = 0.06
var _left_normal: Vector3 = Vector3.UP
var _right_normal: Vector3 = Vector3.UP
var _left_is_step_edge: bool = false
var _right_is_step_edge: bool = false
var _left_step_edge_pitch_rad: float = 0.0
var _right_step_edge_pitch_rad: float = 0.0
var _left_dangle_rad: float = 0.0
var _right_dangle_rad: float = 0.0

var _knee_fwd_ema_init: bool = false
var _knee_fwd_ema_l: float = 0.0
var _knee_fwd_ema_r: float = 0.0
var _knee_bias_l: float = 0.0
var _knee_bias_r: float = 0.0

var _debug_mesh_inst: MeshInstance3D = null
var _debug_imm: ImmediateMesh = null
var _is_setup: bool = false


class _FootProbes:
	var heel: RayCast3D = null
	var toe: RayCast3D = null
	var side: RayCast3D = null

	func set_enabled(val: bool) -> void:
		if is_instance_valid(heel):
			heel.enabled = val
		if is_instance_valid(toe):
			toe.enabled = val
		if is_instance_valid(side):
			side.enabled = val


class _FootProbeResult:
	var sole_delta_y: float = 0.0
	var ankle_delta_y: float = 0.0
	var normal: Vector3 = Vector3.UP
	var hit: bool = false
	var is_step_edge: bool = false
	var step_edge_pitch_rad: float = 0.0


## Initializes native 3-point RayCast3D floor probes and the analytical Two-Bone SkeletonModifier3D.
## Returns false if the skeleton lacks DEF-thigh/DEF-shin/DEF-foot bones.
func setup(body: CharacterBody3D, skeleton: Skeleton3D, insert_before_node: Node = null) -> bool:
	if _is_setup:
		return true
	if not is_instance_valid(body) or not is_instance_valid(skeleton):
		return false

	_hip_l_idx = skeleton.find_bone("DEF-thigh.L")
	_knee_l_idx = skeleton.find_bone("DEF-shin.L")
	_foot_l_idx = skeleton.find_bone("DEF-foot.L")
	_toe_l_idx = skeleton.find_bone("DEF-toe.L")
	_hip_r_idx = skeleton.find_bone("DEF-thigh.R")
	_knee_r_idx = skeleton.find_bone("DEF-shin.R")
	_foot_r_idx = skeleton.find_bone("DEF-foot.R")
	_toe_r_idx = skeleton.find_bone("DEF-toe.R")

	if _hip_l_idx == -1 or _knee_l_idx == -1 or _foot_l_idx == -1:
		return false
	if _hip_r_idx == -1 or _knee_r_idx == -1 or _foot_r_idx == -1:
		return false

	_body = body
	_skeleton = skeleton
	_pelvis_node = _resolve_pelvis_node(body, skeleton)
	_base_pelvis_node_y = _pelvis_node.position.y
	_capsule_bottom_local_y = _compute_capsule_bottom_local_y(body)
	_sphere_collider_gap = maxf(0.0, -_capsule_bottom_local_y) if _capsule_bottom_local_y < -0.02 else 0.0

	_rest_foot_l_basis = skeleton.get_bone_global_rest(_foot_l_idx).basis.orthonormalized()
	_rest_foot_r_basis = skeleton.get_bone_global_rest(_foot_r_idx).basis.orthonormalized()
	var rest_hip_pos := skeleton.get_bone_global_rest(_hip_l_idx).origin
	var rest_knee_pos := skeleton.get_bone_global_rest(_knee_l_idx).origin
	var rest_foot_pos := skeleton.get_bone_global_rest(_foot_l_idx).origin
	_rest_hip_y_skel = rest_hip_pos.y
	_rest_leg_reach_skel = (rest_knee_pos - rest_hip_pos).length() + (rest_foot_pos - rest_knee_pos).length()
	if _toe_l_idx != -1:
		_rest_toe_l_basis = skeleton.get_bone_rest(_toe_l_idx).basis.orthonormalized()
	if _toe_r_idx != -1:
		_rest_toe_r_basis = skeleton.get_bone_rest(_toe_r_idx).basis.orthonormalized()

	_detect_sole_metrics(skeleton, _foot_l_idx, _toe_l_idx)
	_left_ankle_delta_y = _rest_ankle_above_floor_skel + sole_padding
	_right_ankle_delta_y = _rest_ankle_above_floor_skel + sole_padding

	_left_probes = _create_foot_probes("Left")
	_right_probes = _create_foot_probes("Right")

	_ik_modifier = _AnalyticalFootIKModifier.new()
	_ik_modifier.name = "AnalyticalFootIK"
	_ik_modifier.controller = self

	if is_instance_valid(insert_before_node) and insert_before_node.get_parent() == skeleton:
		var insert_idx := insert_before_node.get_index()
		skeleton.add_child(_ik_modifier)
		skeleton.move_child(_ik_modifier, insert_idx)
	else:
		skeleton.add_child(_ik_modifier)

	_is_setup = true
	_apply_active_state(false)
	return true


## Smoothly enables or disables Foot IK; disables native RayCast3Ds when faded out.
func set_ik_enabled(enabled: bool) -> void:
	_ik_wanted = enabled and enable_foot_ik


## Returns the exact vertical pelvis offset currently applied to the character model (in character-local Y).
func get_pelvis_offset_y() -> float:
	if not _is_setup or not enable_foot_ik or not enable_pelvis_offset or not is_instance_valid(_pelvis_node):
		return 0.0
	return _pelvis_node.position.y - _base_pelvis_node_y


## Resets cached offsets (e.g. when recycling a pooled enemy).
func reset() -> void:
	_current_influence = 0.0
	_ground_contact_weight = 1.0
	_left_contact_weight = 0.0
	_right_contact_weight = 0.0
	_pelvis_world_y = 0.0
	_left_sole_delta_y = 0.0
	_right_sole_delta_y = 0.0
	_left_ankle_delta_y = _rest_ankle_above_floor_skel + sole_padding
	_right_ankle_delta_y = _rest_ankle_above_floor_skel + sole_padding
	_left_normal = Vector3.UP
	_right_normal = Vector3.UP
	_left_is_step_edge = false
	_right_is_step_edge = false
	_left_step_edge_pitch_rad = 0.0
	_right_step_edge_pitch_rad = 0.0
	_left_dangle_rad = 0.0
	_right_dangle_rad = 0.0
	_knee_fwd_ema_init = false
	_knee_fwd_ema_l = 0.0
	_knee_fwd_ema_r = 0.0
	_knee_bias_l = 0.0
	_knee_bias_r = 0.0
	if is_instance_valid(_pelvis_node):
		_pelvis_node.position.y = _base_pelvis_node_y
	if is_instance_valid(_debug_mesh_inst):
		_debug_mesh_inst.visible = false
	_apply_active_state(false)


func _resolve_pelvis_node(body: CharacterBody3D, skeleton: Skeleton3D) -> Node3D:
	# Walk up to the direct Node3D model root under body (never overwritten by AnimationTree:position tracks).
	var cur: Node = skeleton
	while is_instance_valid(cur):
		var p := cur.get_parent()
		if p == body and cur is Node3D:
			return cur as Node3D
		cur = p
	return skeleton


func _compute_capsule_bottom_local_y(body: CharacterBody3D) -> float:
	for child in body.get_children():
		if child is CollisionShape3D:
			var col := child as CollisionShape3D
			if is_instance_valid(col.shape):
				var shape: Shape3D = col.shape
				if shape is CapsuleShape3D:
					var cap := shape as CapsuleShape3D
					return col.position.y - (cap.height * 0.5)
				if shape is SphereShape3D:
					var sph := shape as SphereShape3D
					return col.position.y - sph.radius
	return 0.0


func _detect_sole_metrics(skel: Skeleton3D, foot_idx: int, toe_idx: int) -> void:
	var min_y: float = INF
	var sole_min_z: float = INF
	var sole_max_z: float = -INF
	var ankle_origin := skel.get_bone_global_rest(foot_idx).origin

	for child in skel.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if not mi.visible or not is_instance_valid(mi.mesh):
				continue
			var cname: String = mi.name.to_lower()
			if "flipflop" in cname or "crocs" in cname or "sandal" in cname or "slipper" in cname or "shoe" in cname or "boot" in cname or "foot" in cname:
				var xformed_aabb: AABB = mi.transform * mi.mesh.get_aabb()
				var bottom_y: float = xformed_aabb.position.y
				if bottom_y < min_y - 0.0005:
					min_y = bottom_y
					sole_min_z = xformed_aabb.position.z
					sole_max_z = xformed_aabb.end.z
				elif absf(bottom_y - min_y) <= 0.0005:
					sole_min_z = minf(sole_min_z, xformed_aabb.position.z)
					sole_max_z = maxf(sole_max_z, xformed_aabb.end.z)

	var sole_bottom_y: float = min_y if min_y < INF else 0.0
	_rest_ankle_above_floor_skel = clampf(ankle_origin.y - sole_bottom_y, 0.035, 0.25)

	if sole_min_z < INF and sole_max_z > sole_min_z:
		var back_span := maxf(ankle_origin.z - sole_min_z, 0.05)
		var fwd_span := maxf(sole_max_z - ankle_origin.z, 0.14)
		_heel_probe_back_skel = clampf(back_span * 0.4875, 0.034, 0.0675)
		_toe_probe_fwd_skel = clampf(fwd_span * 0.72, 0.14, 0.24)
		_toe_tip_fwd_skel = clampf(fwd_span, 0.18, 0.35)
	elif toe_idx != -1:
		var toe_dist := absf(skel.get_bone_global_rest(toe_idx).origin.z - ankle_origin.z)
		_heel_probe_back_skel = 0.049
		_toe_probe_fwd_skel = clampf(toe_dist * 0.72, 0.14, 0.24)
		_toe_tip_fwd_skel = clampf(toe_dist, 0.18, 0.35)


func _create_foot_probes(side_prefix: String) -> _FootProbes:
	var group := _FootProbes.new()
	group.heel = _create_ray(side_prefix + "HeelRay")
	group.toe = _create_ray(side_prefix + "ToeRay")
	group.side = _create_ray(side_prefix + "SideRay")
	return group


func _create_ray(ray_name: String) -> RayCast3D:
	var rc := RayCast3D.new()
	rc.name = ray_name
	rc.top_level = true
	rc.collision_mask = floor_collision_mask
	rc.target_position = Vector3(0.0, -probe_length, 0.0)
	rc.hit_from_inside = false
	rc.hit_back_faces = false
	rc.collide_with_areas = false
	rc.collide_with_bodies = true
	rc.exclude_parent = true
	if is_instance_valid(_body):
		rc.add_exception(_body)
	add_child(rc)
	return rc


func _apply_active_state(should_run: bool) -> void:
	if _left_probes:
		_left_probes.set_enabled(should_run)
	if _right_probes:
		_right_probes.set_enabled(should_run)
	if is_instance_valid(_ik_modifier):
		_ik_modifier.active = should_run
		_ik_modifier.influence = _current_influence * _ground_contact_weight
	if is_instance_valid(_debug_mesh_inst):
		_debug_mesh_inst.visible = should_run and debug_draw


func _process(delta: float) -> void:
	if not _is_setup or not is_instance_valid(_body) or not is_instance_valid(_skeleton):
		return

	var target_inf := 1.0 if (_ik_wanted and enable_foot_ik) else 0.0
	_current_influence = move_toward(_current_influence, target_inf, influence_blend_speed * delta)

	if _current_influence <= 0.001 and target_inf <= 0.0:
		_current_influence = 0.0
		_pelvis_world_y = 0.0
		if is_instance_valid(_pelvis_node):
			_pelvis_node.position.y = _base_pelvis_node_y
		_apply_active_state(false)
		return

	_apply_active_state(true)


func _ensure_debug_draw() -> void:
	if is_instance_valid(_debug_mesh_inst):
		return
	_debug_imm = ImmediateMesh.new()
	_debug_mesh_inst = MeshInstance3D.new()
	_debug_mesh_inst.name = "FootIKDebugMesh"
	_debug_mesh_inst.top_level = true
	_debug_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debug_mesh_inst.mesh = _debug_imm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	_debug_mesh_inst.material_override = mat
	add_child(_debug_mesh_inst)


func _cast_single_ray(rc: RayCast3D, world_xz: Vector3, start_y: float, ref_sole_y: float, out_points: Array[Vector3], out_normals: Array[Vector3]) -> int:
	rc.global_position = Vector3(world_xz.x, start_y, world_xz.z)
	rc.force_raycast_update()
	if not rc.is_colliding():
		return -1
	var pt := rc.get_collision_point()
	var rel_y := pt.y - ref_sole_y
	if rel_y < -max_step_down - 0.15 or rel_y > max_step_up + 0.15:
		return -1
	var n := rc.get_collision_normal()
	if n.y < 0.35:
		return -1
	out_points.append(pt)
	out_normals.append(n.normalized())
	return out_points.size() - 1


func _probe_foot_ground(
	probes: _FootProbes,
	foot_world_pre: Vector3,
	foot_fwd_xz: Vector3,
	foot_right_xz: Vector3,
	side_sign: float,
	ref_sole_y: float,
	world_clearance: float,
	skel_scale_y: float
) -> _FootProbeResult:
	var res := _FootProbeResult.new()
	res.sole_delta_y = 0.0
	res.ankle_delta_y = world_clearance

	var start_y := ref_sole_y + probe_start_height
	var heel_xz := foot_world_pre - foot_fwd_xz * (_heel_probe_back_skel * skel_scale_y)
	var toe_xz := foot_world_pre + foot_fwd_xz * (_toe_probe_fwd_skel * skel_scale_y)
	var side_xz := toe_xz + foot_right_xz * (_lateral_probe_offset_skel * skel_scale_y * side_sign)

	var pts: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var heel_i := _cast_single_ray(probes.heel, heel_xz, start_y, ref_sole_y, pts, normals)
	var toe_i := _cast_single_ray(probes.toe, toe_xz, start_y, ref_sole_y, pts, normals)
	var side_i := _cast_single_ray(probes.side, side_xz, start_y, ref_sole_y, pts, normals)

	if pts.is_empty():
		return res

	res.hit = true
	var avg_n := Vector3.ZERO
	for n in normals:
		avg_n += n
	avg_n = avg_n.normalized() if avg_n.length_squared() > 0.0001 else Vector3.UP

	# Detect step/curb edges where only front (toe) or only back (heel) detects higher ground.
	var has_step_edge := false
	var step_edge_pitch_signed := 0.0 # + = angle front UP, - = angle front DOWN
	var max_edge_tilt_rad := deg_to_rad(step_edge_foot_tilt_deg)
	if heel_i != -1 and toe_i != -1:
		var heel_to_toe_dy := pts[toe_i].y - pts[heel_i].y
		var seg_horiz := Vector2(pts[toe_i].x - pts[heel_i].x, pts[toe_i].z - pts[heel_i].z).length()
		var ray_slope := (normals[heel_i].y + normals[toe_i].y) * 0.5
		if absf(heel_to_toe_dy) > 0.02 and seg_horiz > 0.05 and ray_slope > 0.96:
			has_step_edge = true
			var raw_pitch := atan2(heel_to_toe_dy, seg_horiz)
			step_edge_pitch_signed = clampf(raw_pitch * 0.6, -max_edge_tilt_rad, max_edge_tilt_rad)
			if heel_to_toe_dy > step_edge_toe_diff:
				res.is_step_edge = true
				res.step_edge_pitch_rad = clampf(raw_pitch, 0.0, deg_to_rad(25.0))
	elif toe_i != -1 and heel_i == -1:
		var toe_above := pts[toe_i].y - ref_sole_y
		if toe_above > 0.02 and normals[toe_i].y > 0.96:
			has_step_edge = true
			step_edge_pitch_signed = clampf(atan2(toe_above, maxf(_toe_probe_fwd_skel * skel_scale_y, 0.12)) * 0.6, 0.0, max_edge_tilt_rad)
	elif heel_i != -1 and toe_i == -1:
		var heel_above := pts[heel_i].y - ref_sole_y
		if heel_above > 0.02 and normals[heel_i].y > 0.96:
			has_step_edge = true
			step_edge_pitch_signed = -clampf(atan2(heel_above, maxf(_heel_probe_back_skel * skel_scale_y + 0.10, 0.12)) * 0.6, 0.0, max_edge_tilt_rad)

	# Compute ground plane normal directly from the 3 sole contacts when surface is continuous,
	# or apply gentle front-up / front-down pitch on crisp step/curb edges.
	var min_hit_y := pts[0].y
	var max_hit_y := pts[0].y
	for pt in pts:
		min_hit_y = minf(min_hit_y, pt.y)
		max_hit_y = maxf(max_hit_y, pt.y)

	if has_step_edge:
		if absf(step_edge_pitch_signed) > 0.0005 and foot_right_xz.length_squared() > 0.0001:
			# +angle around foot_right_xz tilts normal backward -> foot angles UP at toe; -angle -> foot angles DOWN at toe.
			avg_n = (Basis(foot_right_xz.normalized(), step_edge_pitch_signed) * Vector3.UP).normalized()
	else:
		if heel_i != -1 and toe_i != -1 and side_i != -1 and (max_hit_y - min_hit_y) <= 0.28:
			var plane_n := (pts[toe_i] - pts[heel_i]).cross(pts[side_i] - pts[heel_i])
			if plane_n.length_squared() > 0.00001:
				plane_n = plane_n.normalized()
				if plane_n.y < 0.0:
					plane_n = -plane_n
				if plane_n.y >= 0.40:
					avg_n = (plane_n * 0.75 + avg_n * 0.25).normalized()
		elif heel_i != -1 and toe_i != -1 and absf(pts[toe_i].y - pts[heel_i].y) <= 0.28:
			var seg := pts[toe_i] - pts[heel_i]
			var pitch_axis := Vector3.UP.cross(foot_fwd_xz)
			if pitch_axis.length_squared() > 0.0001 and seg.length_squared() > 0.0001:
				var seg_n := pitch_axis.cross(seg).normalized()
				if seg_n.y < 0.0:
					seg_n = -seg_n
				if seg_n.y >= 0.40:
					avg_n = (seg_n * 0.70 + avg_n * 0.30).normalized()

	# Clamp normal tilt by max_foot_tilt_deg.
	var tilt_angle := Vector3.UP.angle_to(avg_n)
	var max_rad := deg_to_rad(max_foot_tilt_deg)
	if tilt_angle > max_rad and tilt_angle > 0.0001:
		var clamp_axis := Vector3.UP.cross(avg_n)
		if clamp_axis.length_squared() > 0.00001:
			avg_n = (Basis(clamp_axis.normalized(), max_rad) * Vector3.UP).normalized()
	res.normal = avg_n

	# Exact minimum ankle Y so the angled sole plane clears all valid contact points.
	# On step edges, keep ankle grounded on the supporting ledge/heel without over-lifting.
	var ny := maxf(avg_n.y, 0.5)
	var required_ankle_y := -INF
	if has_step_edge and heel_i != -1 and toe_i != -1:
		var support_y := pts[heel_i].y
		if pts[toe_i].y > pts[heel_i].y:
			support_y = pts[heel_i].y + (pts[toe_i].y - pts[heel_i].y) * 0.35
		required_ankle_y = support_y + (world_clearance / ny)
	else:
		for pt in pts:
			var dx := pt.x - foot_world_pre.x
			var dz := pt.z - foot_world_pre.z
			var candidate_ankle_y := pt.y + (world_clearance + avg_n.x * dx + avg_n.z * dz) / ny
			if candidate_ankle_y > required_ankle_y:
				required_ankle_y = candidate_ankle_y

	var raw_sole_delta := (required_ankle_y - (world_clearance / ny)) - ref_sole_y
	res.sole_delta_y = clampf(raw_sole_delta, -max_step_down, max_step_up)
	res.ankle_delta_y = res.sole_delta_y + (world_clearance / ny)
	return res


## Evaluates 3-point ground probes, drops pelvis cleanly, coordinates symmetric knee poles, solves hinge-locked legs, and aligns planted feet.
class _AnalyticalFootIKModifier extends SkeletonModifier3D:
	var controller: SimpleFootIK = null

	func _process_modification() -> void:
		if not controller or not controller._is_setup:
			return
		var ctrl := controller
		var body := ctrl._body
		var skel := get_skeleton()
		if not is_instance_valid(body) or not is_instance_valid(skel) or not body.is_inside_tree():
			return

		var dt := clampf(get_process_delta_time(), 0.001, 0.05)

		# Sample pre-IK animated leg poses before adjusting pelvis Y.
		var anim_hip_l := skel.get_bone_global_pose(ctrl._hip_l_idx).origin
		var anim_knee_l := skel.get_bone_global_pose(ctrl._knee_l_idx).origin
		var anim_foot_l_pose := skel.get_bone_global_pose(ctrl._foot_l_idx)
		var anim_hip_r := skel.get_bone_global_pose(ctrl._hip_r_idx).origin
		var anim_knee_r := skel.get_bone_global_pose(ctrl._knee_r_idx).origin
		var anim_foot_r_pose := skel.get_bone_global_pose(ctrl._foot_r_idx)

		var skel_xform_pre := skel.global_transform
		var skel_scale_y := maxf(skel_xform_pre.basis.y.length(), 0.01)
		var pelvis_node := ctrl._pelvis_node
		var pelvis_parent_scale_y := 1.0
		if is_instance_valid(pelvis_node):
			var p_parent := pelvis_node.get_parent()
			if p_parent is Node3D:
				pelvis_parent_scale_y = maxf((p_parent as Node3D).global_transform.basis.y.length(), 0.01)

		var world_clearance := ctrl._rest_ankle_above_floor_skel * skel_scale_y + ctrl.sole_padding
		var foot_l_world_pre := skel_xform_pre * anim_foot_l_pose.origin
		var foot_r_world_pre := skel_xform_pre * anim_foot_r_pose.origin

		# Compute animated foot lift purely in Skeleton3D space (independent of collider offset/floating).
		var anim_stance_skel_y := minf(anim_foot_l_pose.origin.y, anim_foot_r_pose.origin.y)
		var raw_lift_l := (anim_foot_l_pose.origin.y - anim_stance_skel_y) * skel_scale_y
		var raw_lift_r := (anim_foot_r_pose.origin.y - anim_stance_skel_y) * skel_scale_y
		var anim_lift_l := maxf(0.0, raw_lift_l - ctrl.plant_deadzone)
		var anim_lift_r := maxf(0.0, raw_lift_r - ctrl.plant_deadzone)

		# Steady floor reference from collider bottom (prevents full walk-stride pelvis bouncing).
		var floor_ref_y := body.global_position.y + ctrl._capsule_bottom_local_y
		var prev_pelvis_world := ((pelvis_node.position.y - ctrl._base_pelvis_node_y) * pelvis_parent_scale_y) if is_instance_valid(pelvis_node) else 0.0
		var unshifted_stance_sole_y := (minf(foot_l_world_pre.y, foot_r_world_pre.y) - prev_pelvis_world) - world_clearance

		var fallback_fwd := -body.global_transform.basis.z
		fallback_fwd.y = 0.0
		fallback_fwd = fallback_fwd.normalized() if fallback_fwd.length_squared() > 0.0001 else Vector3.FORWARD

		var foot_l_fwd := _compute_foot_fwd_xz(skel_xform_pre.basis, anim_foot_l_pose.basis, ctrl._rest_foot_l_basis, fallback_fwd)
		var foot_r_fwd := _compute_foot_fwd_xz(skel_xform_pre.basis, anim_foot_r_pose.basis, ctrl._rest_foot_r_basis, fallback_fwd)
		var foot_l_right := _compute_right_xz(foot_l_fwd)
		var foot_r_right := _compute_right_xz(foot_r_fwd)

		# Probe 3-point footprint (heel, toe, outer ball) relative to steady floor_ref_y.
		var hit_l := ctrl._probe_foot_ground(ctrl._left_probes, foot_l_world_pre, foot_l_fwd, foot_l_right, -1.0, floor_ref_y, world_clearance, skel_scale_y)
		var hit_r := ctrl._probe_foot_ground(ctrl._right_probes, foot_r_world_pre, foot_r_fwd, foot_r_right, 1.0, floor_ref_y, world_clearance, skel_scale_y)

		# Self-gate contact weight: smoothly release if genuinely airborne (neither foot finds ground within reach).
		var any_hit := hit_l.hit or hit_r.hit
		var target_contact := 1.0 if any_hit else 0.0
		ctrl._ground_contact_weight = move_toward(ctrl._ground_contact_weight, target_contact, ctrl.influence_blend_speed * dt)
		ctrl._left_contact_weight = move_toward(ctrl._left_contact_weight, 1.0 if hit_l.hit else 0.0, ctrl.influence_blend_speed * dt)
		ctrl._right_contact_weight = move_toward(ctrl._right_contact_weight, 1.0 if hit_r.hit else 0.0, ctrl.influence_blend_speed * dt)
		var eff_influence := ctrl._current_influence * ctrl._ground_contact_weight
		influence = eff_influence

		var smooth_t := clampf(1.0 - exp(-ctrl.foot_smooth_speed * dt), 0.0, 1.0)
		var max_v_step := maxf(ctrl.foot_max_vertical_speed * dt, 0.001)
		if hit_l.hit:
			ctrl._left_sole_delta_y = _smooth_foot_height(ctrl._left_sole_delta_y, hit_l.sole_delta_y, smooth_t, max_v_step)
			ctrl._left_ankle_delta_y = _smooth_foot_height(ctrl._left_ankle_delta_y, hit_l.ankle_delta_y, smooth_t, max_v_step)
			ctrl._left_normal = _nlerp_up(ctrl._left_normal, hit_l.normal, smooth_t)
			ctrl._left_is_step_edge = hit_l.is_step_edge
			ctrl._left_step_edge_pitch_rad = lerpf(ctrl._left_step_edge_pitch_rad, hit_l.step_edge_pitch_rad, smooth_t)
		else:
			ctrl._left_normal = _nlerp_up(ctrl._left_normal, Vector3.UP, smooth_t)
			ctrl._left_is_step_edge = false
			ctrl._left_step_edge_pitch_rad = lerpf(ctrl._left_step_edge_pitch_rad, 0.0, smooth_t)

		if hit_r.hit:
			ctrl._right_sole_delta_y = _smooth_foot_height(ctrl._right_sole_delta_y, hit_r.sole_delta_y, smooth_t, max_v_step)
			ctrl._right_ankle_delta_y = _smooth_foot_height(ctrl._right_ankle_delta_y, hit_r.ankle_delta_y, smooth_t, max_v_step)
			ctrl._right_normal = _nlerp_up(ctrl._right_normal, hit_r.normal, smooth_t)
			ctrl._right_is_step_edge = hit_r.is_step_edge
			ctrl._right_step_edge_pitch_rad = lerpf(ctrl._right_step_edge_pitch_rad, hit_r.step_edge_pitch_rad, smooth_t)
		else:
			ctrl._right_normal = _nlerp_up(ctrl._right_normal, Vector3.UP, smooth_t)
			ctrl._right_is_step_edge = false
			ctrl._right_step_edge_pitch_rad = lerpf(ctrl._right_step_edge_pitch_rad, 0.0, smooth_t)

		# Coordinated knee symmetry & forward/backward counter-motion.
		var char_fwd_world := -body.global_transform.basis.z
		var char_fwd_skel := (skel_xform_pre.basis.inverse() * char_fwd_world).normalized()
		var fwd_offset_l := _measure_knee_fwd_offset(anim_hip_l, anim_knee_l, anim_foot_l_pose.origin, char_fwd_skel)
		var fwd_offset_r := _measure_knee_fwd_offset(anim_hip_r, anim_knee_r, anim_foot_r_pose.origin, char_fwd_skel)
		if not ctrl._knee_fwd_ema_init:
			ctrl._knee_fwd_ema_l = fwd_offset_l
			ctrl._knee_fwd_ema_r = fwd_offset_r
			ctrl._knee_fwd_ema_init = true
		else:
			var ema_t := clampf(1.0 - exp(-4.0 * dt), 0.0, 1.0)
			ctrl._knee_fwd_ema_l = lerpf(ctrl._knee_fwd_ema_l, fwd_offset_l, ema_t)
			ctrl._knee_fwd_ema_r = lerpf(ctrl._knee_fwd_ema_r, fwd_offset_r, ema_t)

		var avg_knee_fwd := 0.5 * (ctrl._knee_fwd_ema_l + ctrl._knee_fwd_ema_r)
		var sym_shift_l := (avg_knee_fwd - ctrl._knee_fwd_ema_l) * ctrl.knee_symmetry_strength
		var sym_shift_r := (avg_knee_fwd - ctrl._knee_fwd_ema_r) * ctrl.knee_symmetry_strength

		var foot_l_fwd_pos := (anim_foot_l_pose.origin - anim_hip_l).dot(char_fwd_skel)
		var foot_r_fwd_pos := (anim_foot_r_pose.origin - anim_hip_r).dot(char_fwd_skel)
		var stride_phase := clampf((foot_l_fwd_pos - foot_r_fwd_pos) / 0.35, -1.0, 1.0)
		var step_phase := clampf((ctrl._left_sole_delta_y - ctrl._right_sole_delta_y) / 0.18, -1.0, 1.0)
		# Positive coord_phase => Left is front/higher, Right (back) knee moves forward & Left moves back; negative => opposite.
		var coord_phase := clampf(stride_phase * 0.7 + (-step_phase) * 0.5, -1.0, 1.0)

		var target_bias_l := sym_shift_l
		var target_bias_r := sym_shift_r
		if ctrl.knee_counter_bias > 0.0001:
			var mag := absf(coord_phase)
			if coord_phase >= 0.0:
				var r_step_boost := 1.0 + clampf(ctrl._right_sole_delta_y / 0.18, 0.0, 1.5)
				target_bias_r += ctrl.knee_counter_bias * mag * r_step_boost
				target_bias_l -= ctrl.knee_counter_bias * mag * 0.5 * r_step_boost
			else:
				var l_step_boost := 1.0 + clampf(ctrl._left_sole_delta_y / 0.18, 0.0, 1.5)
				target_bias_l += ctrl.knee_counter_bias * mag * l_step_boost
				target_bias_r -= ctrl.knee_counter_bias * mag * 0.5 * l_step_boost

		var pelvis_t := clampf(1.0 - exp(-ctrl.pelvis_smooth_speed * dt), 0.0, 1.0)
		ctrl._knee_bias_l = lerpf(ctrl._knee_bias_l, target_bias_l, pelvis_t)
		ctrl._knee_bias_r = lerpf(ctrl._knee_bias_r, target_bias_r, pelvis_t)

		# Drop pelvis to lowest hitting terrain surface (plus constant offset for SphereShape3D colliders)
		# and add a subtle, damped vertical walk bob from the stance foot rhythm (when enabled).
		if ctrl.enable_pelvis_offset:
			var lowest_sole_delta := 0.0
			if hit_l.hit and hit_r.hit:
				lowest_sole_delta = minf(ctrl._left_sole_delta_y, ctrl._right_sole_delta_y)
			elif hit_l.hit:
				lowest_sole_delta = ctrl._left_sole_delta_y
			elif hit_r.hit:
				lowest_sole_delta = ctrl._right_sole_delta_y

			var raw_bob := clampf((floor_ref_y + ctrl._sphere_collider_gap) - unshifted_stance_sole_y, -0.08, 0.08)
			var subtle_bob := clampf(raw_bob * ctrl.walk_pelvis_bob_scale, -ctrl.walk_pelvis_bob_max, ctrl.walk_pelvis_bob_max)
			var terrain_pelvis := minf(lowest_sole_delta, 0.0) - ctrl._sphere_collider_gap
			var target_pelvis_world := clampf(terrain_pelvis + subtle_bob, -ctrl.max_pelvis_drop, ctrl.walk_pelvis_bob_max)
			ctrl._pelvis_world_y = lerpf(ctrl._pelvis_world_y, target_pelvis_world, pelvis_t)
			var applied_pelvis_world := ctrl._pelvis_world_y * eff_influence
			if is_instance_valid(pelvis_node):
				pelvis_node.position.y = ctrl._base_pelvis_node_y + (applied_pelvis_world / pelvis_parent_scale_y)
		else:
			ctrl._pelvis_world_y = 0.0
			if is_instance_valid(pelvis_node) and pelvis_node.position.y != ctrl._base_pelvis_node_y:
				pelvis_node.position.y = ctrl._base_pelvis_node_y

		if eff_influence <= 0.001:
			return

		var fade_span := maxf(ctrl.swing_lift_fade_end - ctrl.swing_lift_fade_start, 0.01)
		var plant_l := (1.0 - clampf((anim_lift_l - ctrl.swing_lift_fade_start) / fade_span, 0.0, 1.0)) * ctrl._left_contact_weight
		var plant_r := (1.0 - clampf((anim_lift_r - ctrl.swing_lift_fade_start) / fade_span, 0.0, 1.0)) * ctrl._right_contact_weight

		var skel_xform_now := skel.global_transform
		var foot_l_anim_now_y := (skel_xform_now * anim_foot_l_pose.origin).y
		var foot_r_anim_now_y := (skel_xform_now * anim_foot_r_pose.origin).y
		var raw_target_l_y := lerpf(foot_l_anim_now_y, floor_ref_y + ctrl._left_ankle_delta_y + anim_lift_l, ctrl._left_contact_weight)
		var raw_target_r_y := lerpf(foot_r_anim_now_y, floor_ref_y + ctrl._right_ankle_delta_y + anim_lift_r, ctrl._right_contact_weight)

		# Steady non-breathing world reach floor for pelvis-fixed rigs (Player):
		# keeps ~2.5 cm knee bend reserve so idle hip breathing never pumps dangling feet.
		# Pelvis-offset rigs (Zombies/Anchalee) can have crouched hips below T-pose rest height, so skip T-pose clamping there.
		var target_l_y := raw_target_l_y
		var target_r_y := raw_target_r_y
		var world_shortfall_l := 0.0
		var world_shortfall_r := 0.0
		if not ctrl.enable_pelvis_offset:
			var steady_min_ankle_y := skel_xform_now.origin.y + (ctrl._rest_hip_y_skel - maxf(ctrl._rest_leg_reach_skel - 0.025, 0.2)) * skel_scale_y
			target_l_y = maxf(raw_target_l_y, steady_min_ankle_y)
			target_r_y = maxf(raw_target_r_y, steady_min_ankle_y)
			world_shortfall_l = maxf(0.0, steady_min_ankle_y - raw_target_l_y)
			world_shortfall_r = maxf(0.0, steady_min_ankle_y - raw_target_r_y)

		var target_l_world := Vector3(foot_l_world_pre.x, target_l_y, foot_l_world_pre.z)
		var target_r_world := Vector3(foot_r_world_pre.x, target_r_y, foot_r_world_pre.z)

		# Convert world targets into updated Skeleton3D space (reflecting new pelvis Y).
		var skel_inv := skel_xform_now.affine_inverse()
		var target_l_skel := skel_inv * target_l_world
		var target_r_skel := skel_inv * target_r_world
		var char_fwd_skel_now := (skel_xform_now.basis.inverse() * char_fwd_world).normalized()
		var foot_l_fwd_skel := (skel_xform_now.basis.inverse() * foot_l_fwd).normalized()
		var foot_r_fwd_skel := (skel_xform_now.basis.inverse() * foot_r_fwd).normalized()

		var debug_l := {"active": false}
		var debug_r := {"active": false}

		if ctrl._left_contact_weight > 0.01:
			debug_l = _solve_two_bone_leg(
				ctrl, skel, ctrl._hip_l_idx, ctrl._knee_l_idx, ctrl._foot_l_idx, ctrl._toe_l_idx,
				ctrl._rest_foot_l_basis, ctrl._rest_toe_l_basis,
				anim_hip_l, anim_knee_l, anim_foot_l_pose,
				target_l_skel, char_fwd_skel_now, foot_l_fwd_skel,
				ctrl._left_normal, ctrl._left_sole_delta_y, ctrl._knee_bias_l,
				ctrl._left_is_step_edge, ctrl._left_step_edge_pitch_rad, plant_l, anim_lift_l, world_shortfall_l, skel_scale_y, true, dt
			)
		if ctrl._right_contact_weight > 0.01:
			debug_r = _solve_two_bone_leg(
				ctrl, skel, ctrl._hip_r_idx, ctrl._knee_r_idx, ctrl._foot_r_idx, ctrl._toe_r_idx,
				ctrl._rest_foot_r_basis, ctrl._rest_toe_r_basis,
				anim_hip_r, anim_knee_r, anim_foot_r_pose,
				target_r_skel, char_fwd_skel_now, foot_r_fwd_skel,
				ctrl._right_normal, ctrl._right_sole_delta_y, ctrl._knee_bias_r,
				ctrl._right_is_step_edge, ctrl._right_step_edge_pitch_rad, plant_r, anim_lift_r, world_shortfall_r, skel_scale_y, false, dt
			)

		if ctrl.debug_draw:
			_draw_debug_lines(ctrl, skel_xform_now, debug_l, debug_r)

	func _smooth_foot_height(current: float, target: float, smooth_t: float, max_step: float) -> float:
		var eased := lerpf(current, target, smooth_t)
		var delta := clampf(eased - current, -max_step, max_step)
		return current + delta

	func _nlerp_up(current: Vector3, target: Vector3, weight: float) -> Vector3:
		var blended := current.lerp(target, weight)
		if blended.length_squared() < 0.0001:
			return Vector3.UP
		return blended.normalized()

	func _measure_knee_fwd_offset(hip_pos: Vector3, knee_pos: Vector3, foot_pos: Vector3, fwd_dir: Vector3) -> float:
		var chord := foot_pos - hip_pos
		if chord.length_squared() < 0.0001:
			return 0.0
		var chord_dir := chord.normalized()
		var knee_rel := knee_pos - hip_pos
		var perp := knee_rel - chord_dir * knee_rel.dot(chord_dir)
		return perp.dot(fwd_dir)

	func _compute_foot_fwd_xz(skel_basis: Basis, anim_foot_basis: Basis, rest_foot_basis: Basis, fallback: Vector3) -> Vector3:
		# Rest skeleton forward is +Z (ankle -> toe). Transform by delta rotation from rest to animated pose.
		var delta_basis := anim_foot_basis.orthonormalized() * rest_foot_basis.inverse()
		var world_fwd := skel_basis.orthonormalized() * delta_basis.z
		world_fwd.y = 0.0
		if world_fwd.length_squared() < 0.0001:
			return fallback
		return world_fwd.normalized()

	func _compute_right_xz(fwd_xz: Vector3) -> Vector3:
		var r := fwd_xz.cross(Vector3.UP)
		if r.length_squared() < 0.0001:
			return Vector3.RIGHT
		return r.normalized()

	func _solve_two_bone_leg(
		ctrl: SimpleFootIK,
		skel: Skeleton3D,
		hip_idx: int,
		knee_idx: int,
		foot_idx: int,
		toe_idx: int,
		rest_foot_basis: Basis,
		rest_toe_basis: Basis,
		hip_pos: Vector3,
		knee_pos: Vector3,
		anim_foot_pose: Transform3D,
		target_pos: Vector3,
		char_fwd_skel: Vector3,
		foot_fwd_skel: Vector3,
		world_normal: Vector3,
		sole_delta_y: float,
		knee_bias: float,
		is_step_edge: bool,
		step_edge_pitch_rad: float,
		plant_weight: float,
		anim_lift_world: float,
		world_shortfall: float,
		skel_scale_y: float,
		is_left: bool,
		dt: float
	) -> Dictionary:
		var upper_vec := knee_pos - hip_pos
		var lower_vec := anim_foot_pose.origin - knee_pos
		var len_upper := upper_vec.length()
		var len_lower := lower_vec.length()
		if len_upper < 0.02 or len_lower < 0.02:
			return {"active": false}

		var to_target := target_pos - hip_pos
		var raw_dist := to_target.length()
		if raw_dist < 0.001:
			return {"active": false}

		var min_reach := absf(len_upper - len_lower) + 0.02
		var max_reach := (len_upper + len_lower) * 0.998
		var soft_zone := clampf(ctrl.knee_soft_extension_zone, 0.005, max_reach * 0.25)
		var soft_start := maxf(min_reach, max_reach - soft_zone)
		var clamped_dist := raw_dist
		if clamped_dist < min_reach:
			clamped_dist = min_reach
		elif clamped_dist > soft_start:
			var excess := clamped_dist - soft_start
			clamped_dist = soft_start + soft_zone * (1.0 - exp(-excess / soft_zone))
		var reach_shortfall := maxf(0.0, raw_dist - clamped_dist)
		var dir_target := to_target / raw_dist
		var clamped_target := hip_pos + dir_target * clamped_dist

		# Compute outward direction in skeleton space (+1 for Left +X, -1 for Right -X in 180-deg rigs).
		var skel_basis := skel.global_transform.basis.orthonormalized()
		var target_normal_skel := (skel_basis.inverse() * world_normal).normalized()
		var char_left_skel := target_normal_skel.cross(char_fwd_skel)
		var outward_sign := 1.0
		if char_left_skel.length_squared() > 0.0001:
			var hip_mid_rest := 0.5 * (skel.get_bone_global_rest(ctrl._hip_l_idx).origin + skel.get_bone_global_rest(ctrl._hip_r_idx).origin)
			var hip_rest_rel := skel.get_bone_global_rest(hip_idx).origin - hip_mid_rest
			outward_sign = 1.0 if hip_rest_rel.dot(char_left_skel) >= 0.0 else -1.0

		# Per-leg knee pole: mostly follows the leg's own animated knee bend, stabilized lightly toward foot/body forward + bias.
		var anim_knee_bend := upper_vec - dir_target * upper_vec.dot(dir_target)
		var fallback_pole := foot_fwd_skel.slerp(char_fwd_skel, 0.35).normalized() if foot_fwd_skel.length_squared() > 0.0001 else char_fwd_skel
		# Apply subtle natural outward knee alignment matching toe_out_deg.
		var outward_splay_rad := outward_sign * deg_to_rad(ctrl.toe_out_deg * 0.5)
		fallback_pole = (Basis(target_normal_skel, outward_splay_rad) * fallback_pole)
		var stab_pole := fallback_pole - dir_target * fallback_pole.dot(dir_target)
		var fwd_perp := char_fwd_skel - dir_target * char_fwd_skel.dot(dir_target)

		var pole: Vector3
		if anim_knee_bend.length_squared() > 0.0001:
			var leg_pole := anim_knee_bend.normalized()
			if stab_pole.length_squared() > 0.0001:
				pole = leg_pole.lerp(stab_pole.normalized(), ctrl.knee_forward_stabilize)
			else:
				pole = leg_pole
		elif stab_pole.length_squared() > 0.0001:
			pole = stab_pole.normalized()
		else:
			return {"active": false}

		if fwd_perp.length_squared() > 0.0001 and absf(knee_bias) > 0.0001:
			pole += fwd_perp.normalized() * clampf(knee_bias * 2.5, -0.35, 0.55)
		if pole.length_squared() < 0.0001:
			return {"active": false}
		pole = pole.normalized()

		# Law of cosines for exact knee position in 3D.
		var cos_alpha := clampf((len_upper * len_upper + clamped_dist * clamped_dist - len_lower * len_lower) / (2.0 * len_upper * clamped_dist), -1.0, 1.0)
		var sin_alpha := sqrt(maxf(0.0, 1.0 - cos_alpha * cos_alpha))
		var new_knee_pos := hip_pos + dir_target * (len_upper * cos_alpha) + pole * (len_upper * sin_alpha)

		# 1. Hinge-correct thigh solve: build full aim + knee-plane orthonormal bases before and after.
		var old_upper_dir := upper_vec / len_upper
		var new_upper_dir := (new_knee_pos - hip_pos).normalized()
		var new_hinge_axis := pole.cross(dir_target)
		if new_hinge_axis.length_squared() < 0.00001:
			return {"active": false}
		new_hinge_axis = new_hinge_axis.normalized()

		var old_hinge_axis := upper_vec.cross(lower_vec)
		if old_hinge_axis.length_squared() < 0.00001:
			old_hinge_axis = pole.cross(old_upper_dir)
			if old_hinge_axis.length_squared() < 0.00001:
				old_hinge_axis = new_hinge_axis
		old_hinge_axis = old_hinge_axis.normalized()
		if old_hinge_axis.dot(new_hinge_axis) < 0.0:
			old_hinge_axis = -old_hinge_axis

		var old_x := old_upper_dir.cross(old_hinge_axis).normalized()
		var new_x := new_upper_dir.cross(new_hinge_axis).normalized()
		var b_old := Basis(old_x, old_upper_dir, old_hinge_axis).orthonormalized()
		var b_new := Basis(new_x, new_upper_dir, new_hinge_axis).orthonormalized()
		var hip_delta_basis := (b_new * b_old.inverse()).orthonormalized()
		_rotate_bone_by_skel_delta(skel, hip_idx, hip_delta_basis)

		# 2. Pure 1-DOF hinge rotation for shin (DEF-shin.*) around new_hinge_axis (zero lower-leg twist).
		var cur_knee_pose := skel.get_bone_global_pose(knee_idx)
		var cur_foot_pose := skel.get_bone_global_pose(foot_idx)
		var cur_lower_vec := cur_foot_pose.origin - cur_knee_pose.origin
		var target_lower_vec := clamped_target - cur_knee_pose.origin
		var cur_proj := cur_lower_vec - new_hinge_axis * cur_lower_vec.dot(new_hinge_axis)
		var tgt_proj := target_lower_vec - new_hinge_axis * target_lower_vec.dot(new_hinge_axis)
		var final_lower_dir := target_lower_vec.normalized() if target_lower_vec.length_squared() > 0.0001 else Vector3.DOWN
		if cur_proj.length_squared() > 0.00001 and tgt_proj.length_squared() > 0.00001:
			var hinge_angle := cur_proj.normalized().signed_angle_to(tgt_proj.normalized(), new_hinge_axis)
			_rotate_bone_by_skel_delta(skel, knee_idx, Basis(new_hinge_axis, hinge_angle))

		# 3. Align planted foot sole flat onto ground normal, follow knee yaw + natural toe-out, and enforce ankle pitch limits.
		var anim_basis := anim_foot_pose.basis.orthonormalized()
		var target_basis := anim_basis
		var final_foot_fwd := foot_fwd_skel
		if plant_weight > 0.01:
			var anim_sole_up := (anim_basis * rest_foot_basis.inverse()).y.normalized()
			var align_q := _shortest_arc_quat(anim_sole_up, target_normal_skel)
			var flat_basis := (Basis(align_q) * anim_basis).orthonormalized()

			# Compute foot heading yaw relative to knee plane + natural outward toe-out.
			var flat_fwd := (flat_basis * rest_foot_basis.inverse()).z
			flat_fwd = flat_fwd - target_normal_skel * flat_fwd.dot(target_normal_skel)
			var knee_plane_fwd := pole - target_normal_skel * pole.dot(target_normal_skel)
			if flat_fwd.length_squared() > 0.0001 and knee_plane_fwd.length_squared() > 0.0001:
				var flat_fwd_n := flat_fwd.normalized()
				var knee_fwd_n := knee_plane_fwd.normalized()
				var follow_yaw := flat_fwd_n.signed_angle_to(knee_fwd_n, target_normal_skel) * 0.45
				var step_yaw := deg_to_rad(ctrl.step_up_toe_out_deg) * clampf(sole_delta_y / 0.15, 0.0, 1.0)
				var total_yaw := follow_yaw + outward_sign * (deg_to_rad(ctrl.toe_out_deg) + step_yaw)
				var max_yaw := deg_to_rad(ctrl.max_foot_yaw_follow_deg)
				total_yaw = clampf(total_yaw, -max_yaw, max_yaw)
				flat_basis = (Basis(target_normal_skel, total_yaw) * flat_basis).orthonormalized()

			# Anatomical ankle pitch clamp relative to post-IK shin in the sagittal plane.
			# Never let the clamp rotate the toe downward below the ground plane (which would sink the toe into the floor).
			var foot_fwd_now := (flat_basis * rest_foot_basis.inverse()).z
			var neutral_fwd := final_lower_dir.cross(new_hinge_axis)
			var foot_fwd_sag := foot_fwd_now - new_hinge_axis * foot_fwd_now.dot(new_hinge_axis)
			if neutral_fwd.length_squared() > 0.0001 and foot_fwd_sag.length_squared() > 0.0001:
				var pitch_rad := neutral_fwd.normalized().signed_angle_to(foot_fwd_sag.normalized(), new_hinge_axis)
				var clamped_pitch := clampf(pitch_rad, -deg_to_rad(ctrl.max_dorsiflex_deg), deg_to_rad(ctrl.max_plantarflex_deg))
				var delta_pitch := clamped_pitch - pitch_rad
				if absf(delta_pitch) > 0.0005:
					var test_basis := (Basis(new_hinge_axis, delta_pitch) * flat_basis).orthonormalized()
					var test_fwd := (test_basis * rest_foot_basis.inverse()).z
					if test_fwd.dot(target_normal_skel) >= -0.005:
						flat_basis = test_basis

			target_basis = anim_basis.slerp(flat_basis, plant_weight).orthonormalized()

		# When the knee is stretched at full extension and the foot genuinely floats (>2 cm) above lower ground,
		# smoothly angle the foot downward (plantarflexion) without reacting to small idle breathing motions.
		var shortfall_world := maxf(world_shortfall, reach_shortfall * skel_scale_y)
		var desired_dangle_rad := 0.0
		if shortfall_world > 0.02 and ctrl.max_dangle_pitch_deg > 0.1:
			var dangle_t := clampf((shortfall_world - 0.02) / 0.12, 0.0, 1.0)
			desired_dangle_rad = deg_to_rad(ctrl.max_dangle_pitch_deg) * dangle_t
		var dangle_smooth_t := clampf(1.0 - exp(-6.0 * dt), 0.0, 1.0)
		var applied_dangle_rad := 0.0
		if is_left:
			ctrl._left_dangle_rad = lerpf(ctrl._left_dangle_rad, desired_dangle_rad, dangle_smooth_t)
			applied_dangle_rad = ctrl._left_dangle_rad
		else:
			ctrl._right_dangle_rad = lerpf(ctrl._right_dangle_rad, desired_dangle_rad, dangle_smooth_t)
			applied_dangle_rad = ctrl._right_dangle_rad
		if applied_dangle_rad > 0.0005:
			target_basis = (Basis(new_hinge_axis, applied_dangle_rad) * target_basis).orthonormalized()

		# Toe-tip floor clearance guard: during walk toe-off / heel-strike transitions,
		# prevent downward toe pitch from dipping the front of the foot/flip-flop below the ground plane.
		var cur_foot_fwd := (target_basis * rest_foot_basis.inverse()).z.normalized()
		var down_dot := -cur_foot_fwd.dot(target_normal_skel)
		var available_clearance := anim_lift_world + shortfall_world
		var max_down_sin := clampf(available_clearance / maxf(ctrl._toe_tip_fwd_skel * skel_scale_y, 0.12), 0.0, 1.0)
		if down_dot > max_down_sin:
			var lift_axis := cur_foot_fwd.cross(target_normal_skel)
			if lift_axis.length_squared() > 0.00001:
				var excess_rad := asin(clampf(down_dot, -1.0, 1.0)) - asin(max_down_sin)
				target_basis = (Basis(lift_axis.normalized(), excess_rad) * target_basis).orthonormalized()

		final_foot_fwd = (target_basis * rest_foot_basis.inverse()).z

		var foot_pose := skel.get_bone_pose(foot_idx)
		var foot_parent := skel.get_bone_parent(foot_idx)
		if foot_parent != -1:
			var parent_basis := skel.get_bone_global_pose(foot_parent).basis.orthonormalized()
			foot_pose.basis = (parent_basis.inverse() * target_basis).orthonormalized()
		else:
			foot_pose.basis = target_basis
		skel.set_bone_pose(foot_idx, foot_pose)

		# 4. Toe bone handling: keep flat on continuous ground, or allow upward dorsiflexion bend on step edges.
		if toe_idx != -1 and plant_weight > 0.01:
			var toe_pose := skel.get_bone_pose(toe_idx)
			var desired_toe_basis := rest_toe_basis
			if is_step_edge and step_edge_pitch_rad > 0.001:
				var toe_parent := skel.get_bone_parent(toe_idx)
				if toe_parent != -1:
					var toe_parent_basis := skel.get_bone_global_pose(toe_parent).basis.orthonormalized()
					var local_hinge := (toe_parent_basis.inverse() * new_hinge_axis).normalized()
					desired_toe_basis = (Basis(local_hinge, -step_edge_pitch_rad) * rest_toe_basis).orthonormalized()
			var toe_blend := plant_weight * (0.65 if is_step_edge else 1.0)
			toe_pose.basis = toe_pose.basis.orthonormalized().slerp(desired_toe_basis, toe_blend).orthonormalized()
			skel.set_bone_pose(toe_idx, toe_pose)

		return {
			"active": true,
			"knee": new_knee_pos,
			"hip": hip_pos,
			"pole_end": new_knee_pos + pole * 0.25,
			"foot": clamped_target,
			"foot_fwd_end": clamped_target + final_foot_fwd.normalized() * 0.25,
		}

	func _draw_debug_lines(ctrl: SimpleFootIK, skel_xform: Transform3D, dbg_l: Dictionary, dbg_r: Dictionary) -> void:
		ctrl._ensure_debug_draw()
		if not is_instance_valid(ctrl._debug_imm) or not is_instance_valid(ctrl._debug_mesh_inst):
			return
		ctrl._debug_mesh_inst.visible = true
		var imm := ctrl._debug_imm
		imm.clear_surfaces()
		imm.surface_begin(Mesh.PRIMITIVE_LINES)
		for dbg in [dbg_l, dbg_r]:
			if not dbg.get("active", false):
				continue
			var hip_w: Vector3 = skel_xform * (dbg["hip"] as Vector3)
			var knee_w: Vector3 = skel_xform * (dbg["knee"] as Vector3)
			var pole_w: Vector3 = skel_xform * (dbg["pole_end"] as Vector3)
			var foot_w: Vector3 = skel_xform * (dbg["foot"] as Vector3)
			var fwd_w: Vector3 = skel_xform * (dbg["foot_fwd_end"] as Vector3)
			imm.surface_set_color(Color.CYAN)
			imm.surface_add_vertex(hip_w)
			imm.surface_add_vertex(knee_w)
			imm.surface_add_vertex(knee_w)
			imm.surface_add_vertex(foot_w)
			imm.surface_set_color(Color.YELLOW)
			imm.surface_add_vertex(knee_w)
			imm.surface_add_vertex(pole_w)
			imm.surface_set_color(Color.GREEN)
			imm.surface_add_vertex(foot_w)
			imm.surface_add_vertex(fwd_w)
		imm.surface_end()

	func _rotate_bone_by_skel_delta(skel: Skeleton3D, bone_idx: int, skel_delta_basis: Basis) -> void:
		var bone_pose := skel.get_bone_pose(bone_idx)
		var global_basis := skel.get_bone_global_pose(bone_idx).basis.orthonormalized()
		var parent_idx := skel.get_bone_parent(bone_idx)
		if parent_idx != -1:
			var parent_basis := skel.get_bone_global_pose(parent_idx).basis.orthonormalized()
			bone_pose.basis = (parent_basis.inverse() * skel_delta_basis * global_basis).orthonormalized()
		else:
			bone_pose.basis = (skel_delta_basis * global_basis).orthonormalized()
		skel.set_bone_pose(bone_idx, bone_pose)

	func _shortest_arc_quat(from_dir: Vector3, to_dir: Vector3) -> Quaternion:
		var dot := clampf(from_dir.dot(to_dir), -1.0, 1.0)
		if dot > 0.99999:
			return Quaternion.IDENTITY
		if dot < -0.99999:
			var ortho := from_dir.cross(Vector3.RIGHT)
			if ortho.length_squared() < 0.001:
				ortho = from_dir.cross(Vector3.FORWARD)
			return Quaternion(ortho.normalized(), PI)
		return Quaternion(from_dir, to_dir).normalized()
