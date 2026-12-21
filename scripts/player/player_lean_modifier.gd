extends SkeletonModifier3D
class_name PlayerLeanModifier

@export var pivot_bone: String = "DEF-spine"

@export var max_tilt_angle: float = 6.0 # in degrees
@export var max_backward_tilt_angle: float = 5.0 # in degrees
@export var tilt_speed: float = 10.0
@export var sprint_tilt_multiplier: float = 1.8 # extra tilt multiplier when sprinting (+25%)
@export var mouse_rotation_tilt_boost: float = 1.8 # extra tilt multiplier when rotating with mouse during locomotion (+10%)
@export var combined_side_tilt_reduction: float = 0.0 # reduction of side tilt during combined diagonal input W+A/D (-35%)
@export var invert_turn_lean: bool = false # Toggle to invert turning lean direction

@export_group("Body Bobbing")
@export var bobbing_amount: float = 0.015
@export var bobbing_sway_amount: float = 0.0075
@export var bobbing_speed: float = 8.0
@export var arm_bob_multiplier: float = 1.5 # How much more the arms bounce compared to the body
@export var arm_sway_multiplier: float = 3.0 # How much the chest twists to create left/right weapon sway
@export var sprint_bobbing_speed_multiplier: float = 1.3
@export var sprint_bobbing_amount_multiplier: float = 1.5

@export_group("Spine Lean Multipliers")
@export var spine_tilt_multiplier: float = 1.0
@export var chest_tilt_multiplier: float = 0.5 # keep lower to prevent shoulder clipping
@export var head_tilt_multiplier: float = 0.5

@export_group("Arm Exaggeration Settings")
@export var arm_tilt_multiplier: float = 1.0 # make arms tilt faster than body

@export_subgroup("Left Arm Offsets")
@export var left_arm_inward_x_offset: float = 0.1 # when leaning right (moving left)
@export var left_arm_outward_x_offset: float = -0.3 # when leaning left (moving right)
@export var left_arm_extra_z_offset: float = -0.3

@export_subgroup("Right Arm Offsets")
@export var right_arm_inward_x_offset: float = 0.5 # when leaning left (moving right)
@export var right_arm_outward_x_offset: float = -0.3 # when leaning right (moving left)
@export var right_arm_extra_z_offset: float = -0.3

var current_velocity: Vector3 = Vector3.ZERO
var prev_local_velocity: Vector3 = Vector3.ZERO
var prev_input_dir: Vector2 = Vector2.ZERO

@export_group("Acceleration & Stopping Lean Settings")
@export var acceleration_tilt_sensitivity: float = 0.06 # Radians of tilt per m/s^2 of acceleration
@export var stopping_cubic_overshoot_amount: float = 0.08 # Radians of initial cubic overshoot on stop

var stop_momentum_timer: float = 0.0
var stop_momentum_duration: float = 0.30
var stop_momentum_dir: Vector2 = Vector2.ZERO
var stop_was_sprinting: bool = false

var input_dir: Vector2 = Vector2.ZERO
var _smooth_input_dir: Vector2 = Vector2.ZERO
var _smooth_local_accel: Vector3 = Vector3.ZERO
var _combined_side_factor: float = 1.0
var is_sprinting: bool = false
var sprint_transition_factor: float = 0.0
var is_aiming: bool = false
var is_reloading: bool = false
var is_rotating_in_place: bool = false
var is_grab: bool = false
var is_quick_turn: bool = false
var _quick_turn_weight: float = 0.0
var is_action_state: bool = false
var _action_decay_weight: float = 0.0
var rotating_in_place_speed: float = 0.0
var angular_velocity: float = 0.0
var current_tilt_x: float = 0.0
var current_tilt_z: float = 0.0
var _debug_non_zero_printed: bool = false
var _bob_time: float = 0.0
var _current_bob_weight: float = 0.0
@export_group("Procedural Shoulder Recoil")
@export var enable_shoulder_recoil: bool = true
@export var shoulder_recoil_multiplier: float = 1.0
@export_range(0.0, 1.5, 0.05) var left_shoulder_recoil_scale: float = 1.0
@export var shoulder_kick_z: float = 0.08
@export var shoulder_kick_pitch: float = 0.12
@export var shoulder_recoil_recovery_speed: float = 14.0

@export_group("Procedural Shoulder Aim Sway")
@export var enable_shoulder_aim_sway: bool = true
@export var arm_crosshair_coupling: float = 0.003
@export var body_sway_coupling: float = 0.0008

@export_group("Procedural Body Recoil (DEF-spine.003)")
@export var enable_body_recoil: bool = true
@export var body_kick_pitch: float = 0.04
@export var body_recoil_recovery_speed: float = 10.0

var shoulder_recoil_pos: Vector3 = Vector3.ZERO
var shoulder_recoil_rot: Vector3 = Vector3.ZERO
var body_recoil_rot: float = 0.0

@export_group("SuperPump Arm Shake")
@export var superpump_shake_pos_amplitude: float = 0.0045
@export var superpump_shake_rot_amplitude: float = 0.018
@export var superpump_shake_frequency: float = 52.0

var superpump_shake_intensity: float = 0.0
var _superpump_shake_time: float = 0.0
var _superpump_release_pop: float = 0.0

@export_group("Reload Fail Arm Shake")
@export var reload_fail_shake_intensity: float = 0.9
@export var reload_fail_shake_pos_amplitude: float = 0.042
@export var reload_fail_shake_rot_amplitude: float = 0.14
@export var reload_fail_shake_duration: float = 0.15

var _reload_fail_shake_timer: float = 0.0
var _reload_fail_shake_duration: float = 0.15
var _reload_fail_shake_peak: float = 0.0

func trigger_reload_fail_shake(intensity: float = -1.0, duration: float = -1.0) -> void:
	_reload_fail_shake_peak = reload_fail_shake_intensity if intensity < 0.0 else clampf(intensity, 0.0, 1.0)
	_reload_fail_shake_duration = maxf(reload_fail_shake_duration if duration < 0.0 else duration, 0.01)
	_reload_fail_shake_timer = _reload_fail_shake_duration
	trigger_shoulder_recoil(0.06, 0.09)

func trigger_superpump_release_pop(kick: float = 0.045) -> void:
	_superpump_release_pop = kick
	if enable_body_recoil:
		body_recoil_rot += body_kick_pitch * 0.85

func trigger_shoulder_recoil(kick_z: float = 0.08, kick_pitch: float = 0.12) -> void:
	if not enable_shoulder_recoil:
		return
	shoulder_recoil_pos.z += kick_z * shoulder_recoil_multiplier
	shoulder_recoil_rot.x += kick_pitch * shoulder_recoil_multiplier
	# Body gets a small sympathetic knockback on every shot
	if enable_body_recoil:
		body_recoil_rot += body_kick_pitch * shoulder_recoil_multiplier

var current_global_bob_offset: Vector3 = Vector3.ZERO
var current_bob_x: float = 0.0
var current_bob_y: float = 0.0

# Bone names categorized by group
var spine_bones: Array[String] = ["DEF-spine", "ORG-spine"]
var chest_bones: Array[String] = ["DEF-spine.003", "ORG-spine.003"]
var head_bones: Array[String] = ["DEF-spine.006"]
var ik_parent_bones: Array[String] = [
	"MCH-hand_ik.parent.L",
	"MCH-hand_ik.parent.R",
	"MCH-upper_arm_ik_target.parent.L",
	"MCH-upper_arm_ik_target.parent.R"
]

static func _decay_factor(speed: float, delta: float) -> float:
	return clampf(1.0 - exp(-speed * delta), 0.0, 1.0)

func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if not skeleton:
		return

	var pivot_idx = skeleton.find_bone(pivot_bone)
	if pivot_idx == -1:
		return

	var delta = get_process_delta_time()
	if delta <= 0.0:
		delta = get_physics_process_delta_time()
	if delta <= 0.0:
		delta = 0.016 # fallback
	delta = clampf(delta, 0.001, 0.05)

	# Smooth input vector to eliminate digital snap discontinuities when changing keys
	_smooth_input_dir = _smooth_input_dir.lerp(input_dir, _decay_factor(12.0, delta))

	# 1. Base input tilt (smooth continuous sprint ramping: 6.0 deg walk -> 9.0 deg sprint)
	var target_sprint_factor = 1.0 if is_sprinting else 0.0
	sprint_transition_factor = lerpf(sprint_transition_factor, target_sprint_factor, _decay_factor(5.0, delta))
	var current_sprint_mult = lerpf(1.0, sprint_tilt_multiplier, sprint_transition_factor)

	# Mouse rotation tilt boost is 100% effective during walk/run, and 50% effective during sprint
	var mouse_rot_effectiveness = lerpf(1.0, 0.50, sprint_transition_factor)
	var effective_mouse_rot_boost = 1.0 + (mouse_rotation_tilt_boost - 1.0) * mouse_rot_effectiveness

	# Dynamic mouse rotation boost on locomotive & sprint spine tilt
	var rot_intensity = clampf(abs(angular_velocity) / 2.0, 0.0, 1.0)
	var rot_boost = lerpf(1.0, effective_mouse_rot_boost, rot_intensity)

	var active_max_tilt = max_tilt_angle * current_sprint_mult * rot_boost
	var active_backward_tilt = max_backward_tilt_angle * current_sprint_mult * rot_boost

	# 2. Local Velocity & Turning Velocity Symmetrical Base Pitch and Base Roll (100% Symmetrical Pitch/Roll Multipliers)
	var player_basis = skeleton.global_transform.basis
	var local_vel = player_basis.inverse() * current_velocity
	
	# Dynamic reference speeds that scale continuously between Walk and Sprint
	var target_ref_speed_z = lerpf(3.0, 5.5, sprint_transition_factor) if local_vel.z < 0.0 else 2.0
	var target_ref_speed_x = lerpf(2.0, 3.5, sprint_transition_factor)
	
	var vel_ratio_z = clampf(-local_vel.z / target_ref_speed_z, -1.2, 1.2) # Positive = forward velocity

	var base_pitch = 0.0
	if vel_ratio_z > 0.0:
		base_pitch = deg_to_rad(-vel_ratio_z * active_max_tilt * 0.81) # Negative pitch = Forward Lean (+25% during sprint, +10% during mouse rotation)!
	else:
		base_pitch = deg_to_rad(-vel_ratio_z * active_backward_tilt * 0.81) # Positive pitch = Backward Lean!

	# Symmetrical lateral velocity and turning velocity combination (10.0 deg Max Mouse Turn Tilt Cap, boosted by effective_mouse_rot_boost)
	var turn_sign = 1.0 if invert_turn_lean else -1.0
	var turn_max_tilt_deg = 10.0 * current_sprint_mult * effective_mouse_rot_boost
	var turn_max_tilt_rad = deg_to_rad(turn_max_tilt_deg)
	var pure_turn_roll = deg_to_rad(clampf(angular_velocity * turn_sign * 2.25 * effective_mouse_rot_boost, -turn_max_tilt_deg, turn_max_tilt_deg))
	
	var phys_vel_ratio_x = clampf(-local_vel.x / target_ref_speed_x, -1.2, 1.2)
	var phys_roll = deg_to_rad(phys_vel_ratio_x * active_max_tilt * 0.81)

	# Blend physical movement roll and pure turning roll symmetrically (100% Equal Angle Width for OFF and ON)
	var pure_turn_mag = deg_to_rad(clampf(-angular_velocity * 2.25 * effective_mouse_rot_boost, -turn_max_tilt_deg, turn_max_tilt_deg))
	var move_weight = clampf(Vector3(local_vel.x, 0.0, local_vel.z).length() / 2.0, 0.0, 1.0)
	var moving_roll = phys_roll + pure_turn_mag * 0.40
	var base_roll = lerpf(pure_turn_roll, moving_roll, move_weight)
	base_roll = clampf(base_roll, -turn_max_tilt_rad, turn_max_tilt_rad)

	# Smooth in-out lerp transition for combined diagonal side lean reduction (-35%)
	var is_combined_input = (abs(_smooth_input_dir.x) > 0.1) and (abs(_smooth_input_dir.y) > 0.1)
	var target_combined_factor = (1.0 - combined_side_tilt_reduction) if is_combined_input else 1.0
	_combined_side_factor = lerpf(_combined_side_factor, target_combined_factor, _decay_factor(8.0, delta))
	base_roll *= _combined_side_factor

	# Hold & Release Direction Reversal Lean Inertia:
	# Holds momentum lean while physical velocity decelerates through pivot, releasing smoothly into new direction as velocity crosses zero
	if abs(_smooth_input_dir.y) > 0.1 and abs(local_vel.z) > 0.3:
		var vel_input_sign = -1.0 if local_vel.z < 0.0 else 1.0
		if sign(_smooth_input_dir.y) != sign(vel_input_sign):
			var momentum_pitch = deg_to_rad(-active_max_tilt * 0.81) if local_vel.z < 0.0 else deg_to_rad(active_backward_tilt * 0.81)
			var hold_weight = lerpf(0.0, 1.0, abs(local_vel.z) / 3.0)
			base_pitch = lerpf(base_pitch, momentum_pitch, hold_weight)

	if abs(_smooth_input_dir.x) > 0.1 and abs(local_vel.x) > 0.3:
		var vel_side_sign = -1.0 if local_vel.x < 0.0 else 1.0
		if sign(_smooth_input_dir.x) != sign(vel_side_sign):
			var momentum_roll = deg_to_rad(active_max_tilt * 0.81) if local_vel.x < 0.0 else deg_to_rad(-active_max_tilt * 0.81)
			var hold_weight = lerpf(0.0, 1.0, abs(local_vel.x) / 3.0)
			base_roll = lerpf(base_roll, momentum_roll, hold_weight)

	# 3. Additive Local Acceleration Boost (Symmetrical 0.15 Pitch and Roll coefficient)
	var raw_local_accel = Vector3.ZERO
	if delta > 0.001:
		raw_local_accel = (local_vel - prev_local_velocity) / delta
		# Clamp acceleration to realistic physical threshold to prevent frame-spike spikes
		raw_local_accel.x = clampf(raw_local_accel.x, -35.0, 35.0)
		raw_local_accel.y = clampf(raw_local_accel.y, -35.0, 35.0)
		raw_local_accel.z = clampf(raw_local_accel.z, -35.0, 35.0)
	prev_local_velocity = local_vel
	_smooth_local_accel = _smooth_local_accel.lerp(raw_local_accel, _decay_factor(8.0, delta))

	# Additive acceleration pitch and roll boost (Only when accelerating INTO movement)
	var accel_forward = -_smooth_local_accel.z
	var add_accel_pitch = deg_to_rad(-accel_forward * 0.15) if accel_forward > 0.0 else 0.0
	
	# Only apply side acceleration boost when accelerating into active side input to eliminate opposite-direction stop spikes
	var is_accelerating_side = (input_dir.x != 0.0) and (sign(_smooth_local_accel.x) == sign(local_vel.x))
	var add_accel_roll = deg_to_rad(-_smooth_local_accel.x * 0.15) if is_accelerating_side else 0.0

	# 4. High-Visibility Additive Stopping & 180° Reversal Overshoot Impulse
	var is_180_y = (
		input_dir.y != 0.0 
		and prev_input_dir.y != 0.0 
		and sign(input_dir.y) != sign(prev_input_dir.y)
	)
	var is_180_x = (
		input_dir.x != 0.0 
		and prev_input_dir.x != 0.0 
		and sign(input_dir.x) != sign(prev_input_dir.x)
	)
	var is_180_reversal = is_180_y or is_180_x

	var is_90_change = (
		input_dir != Vector2.ZERO 
		and prev_input_dir != Vector2.ZERO 
		and abs(input_dir.dot(prev_input_dir)) < 0.2
	)

	if input_dir != Vector2.ZERO and not is_180_reversal and not is_90_change:
		# Capture live moving tilt state while moving
		stop_momentum_dir = Vector2(current_tilt_x, current_tilt_z)
		stop_was_sprinting = is_sprinting
		if stop_momentum_dir.length_squared() < 0.0001:
			stop_momentum_dir = Vector2(base_pitch, base_roll)
		stop_momentum_timer = 0.0 # Clear stopping timer whenever normal active input is present
	elif is_180_reversal and stop_momentum_dir.length_squared() > 0.0001:
		stop_momentum_duration = 0.30
		stop_momentum_timer = 0.30 # Full duration / 180-deg reversal pivot plant (100% impulse)
	elif is_90_change and stop_momentum_dir.length_squared() > 0.0001:
		stop_momentum_duration = 0.15
		stop_momentum_timer = 0.15 # Half duration / 90-deg turn pivot plant (50% impulse)
	elif input_dir == Vector2.ZERO and prev_input_dir != Vector2.ZERO and stop_momentum_dir.length_squared() > 0.0001:
		stop_momentum_duration = 0.45
		stop_momentum_timer = 0.45 # Extended duration for smooth organic footstep stopping step
	prev_input_dir = input_dir

	var stopping_overshoot_x = 0.0
	var stopping_overshoot_z = 0.0
	var is_stopping_active = false
	if stop_momentum_timer > 0.0:
		stop_momentum_timer -= delta
		is_stopping_active = true
		var duration = maxf(stop_momentum_duration, 0.05)
		var elapsed_t = clampf((duration - stop_momentum_timer) / duration, 0.0, 1.0)
		
		# Organic Hold & Release curve:
		# Initial footstep plant overshoots (+80% impulse push), holds momentum stably, then smoothsteps back to 0
		var impulse_bump = sin(elapsed_t * PI) * 0.80
		var decay_fade = smoothstep(1.0, 0.0, elapsed_t)
		var overshoot_factor = (1.0 + impulse_bump) * decay_fade
		
		stopping_overshoot_x = stop_momentum_dir.x * overshoot_factor * 1.30
		stopping_overshoot_z = stop_momentum_dir.y * overshoot_factor * 1.30

	# 5. Pure Additive Target Tilt Combination (100% Symmetrical Pitch & Roll Formula with Reversal Overshoot Push)
	var active_tilt_x = base_pitch + add_accel_pitch
	var active_tilt_z = base_roll + add_accel_roll

	var target_tilt_x = 0.0
	var target_tilt_z = 0.0

	if is_stopping_active and input_dir != Vector2.ZERO:
		# During a 180° direction reversal pivot, first overshoot/push toward the previous movement direction before lerping into the new direction
		var duration = maxf(stop_momentum_duration, 0.05)
		var elapsed_t = clampf((duration - stop_momentum_timer) / duration, 0.0, 1.0)
		var impulse_bump = sin(elapsed_t * PI) * 0.40
		var overshoot_weight = cos(elapsed_t * PI * 0.5)
		
		target_tilt_x = lerpf(active_tilt_x, stop_momentum_dir.x * (1.0 + impulse_bump), overshoot_weight) * spine_tilt_multiplier
		target_tilt_z = lerpf(active_tilt_z, stop_momentum_dir.y * (1.0 + impulse_bump), overshoot_weight) * spine_tilt_multiplier
	else:
		var input_weight = clampf(_smooth_input_dir.length(), 0.0, 1.0)
		target_tilt_x = lerpf(stopping_overshoot_x, active_tilt_x, input_weight) * spine_tilt_multiplier
		target_tilt_z = lerpf(stopping_overshoot_z, active_tilt_z, input_weight) * spine_tilt_multiplier

	# Soft tilt boundary damping via lerpf (dynamic safety boundary scaling with multipliers)
	var max_allowed_deg = 16.0 * maxf(1.0, current_sprint_mult) * maxf(1.0, effective_mouse_rot_boost) * maxf(1.0, spine_tilt_multiplier)
	var max_allowed_rad = deg_to_rad(max_allowed_deg)
	if abs(target_tilt_x) > max_allowed_rad:
		target_tilt_x = lerpf(target_tilt_x, sign(target_tilt_x) * max_allowed_rad, _decay_factor(10.0, delta))
	if abs(target_tilt_z) > max_allowed_rad:
		target_tilt_z = lerpf(target_tilt_z, sign(target_tilt_z) * max_allowed_rad, _decay_factor(10.0, delta))

	# Smooth lerp decay and recovery of all lean/tilt features during Action States (Aim, Reload, Grab, Get_hit, Takedown, Die)
	var is_in_action_state = is_aiming or is_reloading or is_grab or is_quick_turn or is_action_state
	var target_action_weight = 1.0 if is_in_action_state else 0.0
	_action_decay_weight = lerpf(_action_decay_weight, target_action_weight, _decay_factor(8.0, delta))
	var master_action_scale = lerpf(1.0, 0.0, _action_decay_weight)

	target_tilt_x *= master_action_scale
	target_tilt_z *= master_action_scale

	if is_in_action_state:
		stop_momentum_timer = 0.0

	# Smoothly interpolate current tilts toward target with continuous organic lerp speed
	var active_tilt_speed = tilt_speed
	if is_stopping_active:
		var duration = maxf(stop_momentum_duration, 0.05)
		var elapsed_t = clampf((duration - stop_momentum_timer) / duration, 0.0, 1.0)
		if input_dir != Vector2.ZERO:
			# 180° Reversal: Lerp speed starts SLOW (holding the plant in direction A) and GRADUALLY ACCELERATES into direction D!
			var speed_multiplier = lerpf(0.8, 2.8, elapsed_t * elapsed_t)
			active_tilt_speed = tilt_speed * speed_multiplier
		else:
			# Stopping (input released to zero): Continuous steady lerp speed so spine follows the smooth mathematical curve without speed snaps
			var speed_multiplier = lerpf(1.5, 1.2, elapsed_t)
			active_tilt_speed = tilt_speed * speed_multiplier
	var tilt_lerp_w = _decay_factor(active_tilt_speed, delta)
	current_tilt_x = lerp_angle(current_tilt_x, target_tilt_x, tilt_lerp_w)
	current_tilt_z = lerp_angle(current_tilt_z, target_tilt_z, tilt_lerp_w)

	if not _debug_non_zero_printed and input_dir != Vector2.ZERO:
		_debug_non_zero_printed = true
		print("[SpineLeanModifier] First non-zero input: ", input_dir)
		print("  Pivot: ", pivot_bone, " idx: ", pivot_idx)

	var pivot_pos = skeleton.get_bone_global_pose(pivot_idx).origin

	# Calculate and apply body bobbing
	# Bob when moving or when rotating in place.
	# No bobbing when aiming, reloading, grabbed, or in action states
	var should_bob = (input_dir != Vector2.ZERO or is_rotating_in_place) and not is_in_action_state
	var target_bob_weight = 1.0 if should_bob else 0.0
	_current_bob_weight = lerpf(_current_bob_weight, target_bob_weight, _decay_factor(6.0, delta))

	# Continuous smooth lerp between Walk and Sprint bobbing parameters
	var walk_speed = bobbing_speed
	var sprint_speed = bobbing_speed * sprint_bobbing_speed_multiplier
	var active_bob_speed = lerpf(walk_speed, sprint_speed, sprint_transition_factor)

	var walk_amount = bobbing_amount
	var sprint_amount = bobbing_amount * sprint_bobbing_amount_multiplier
	var active_bob_amount = lerpf(walk_amount, sprint_amount, sprint_transition_factor)

	var walk_sway = bobbing_sway_amount
	var sprint_sway = bobbing_sway_amount * sprint_bobbing_amount_multiplier
	var active_sway_amount = lerpf(walk_sway, sprint_sway, sprint_transition_factor)

	if is_rotating_in_place and input_dir == Vector2.ZERO:
		active_bob_speed = (2.0 * PI / 1.06) * rotating_in_place_speed * 0.75
		active_bob_amount *= 0.7
		active_sway_amount *= 0.7

	# Advance bob time continuously while weight is active to guarantee smooth phase transition
	if _current_bob_weight > 0.001:
		_bob_time += delta * active_bob_speed

	var bob_y = abs(sin(_bob_time)) * active_bob_amount * _current_bob_weight * master_action_scale
	var bob_x = sin(_bob_time) * active_sway_amount * _current_bob_weight * master_action_scale
	
	# Expose pure values for camera-based aiming offsets (reversed to create weapon lag)
	current_bob_x = -bob_x
	current_bob_y = -bob_y
	
	var pivot_pose = skeleton.get_bone_pose(pivot_idx)
	
	# Calculate the true UP and RIGHT vectors in the parent bone's local space
	var parent_idx = skeleton.get_bone_parent(pivot_idx)
	var up_dir_local = Vector3(0, 1, 0)
	var right_dir_local = Vector3(1, 0, 0)
	if parent_idx != -1:
		var parent_global_pose = skeleton.get_bone_global_pose(parent_idx)
		up_dir_local = parent_global_pose.basis.inverse() * Vector3(0, 1, 0)
		right_dir_local = parent_global_pose.basis.inverse() * Vector3(1, 0, 0)
		
	pivot_pose.origin += up_dir_local.normalized() * bob_y
	pivot_pose.origin += right_dir_local.normalized() * bob_x
	skeleton.set_bone_pose(pivot_idx, pivot_pose)
	
	# Create a global offset vector to apply to the detached IK arms (and aim target)
	current_global_bob_offset = Vector3(bob_x, bob_y, 0) * arm_bob_multiplier

	# 1. Apply tilt to the spine bones (add Yaw for weapon sway!)
	_apply_tilt_to_group(skeleton, spine_bones, current_tilt_x * spine_tilt_multiplier, current_tilt_z * spine_tilt_multiplier, current_bob_x * arm_sway_multiplier)
	
	# 2. Apply tilt to the chest bones
	_apply_tilt_to_group(skeleton, chest_bones, current_tilt_x * chest_tilt_multiplier, current_tilt_z * chest_tilt_multiplier, current_bob_x * arm_sway_multiplier)

	# 3. Apply tilt to the head bones (only when NOT aiming so HeadLookAt has full control without modifier conflict)
	if not is_aiming:
		_apply_tilt_to_group(skeleton, head_bones, current_tilt_x * head_tilt_multiplier, current_tilt_z * head_tilt_multiplier)

	# 4. Apply exaggerated tilt and translation shift to the arm/hand IK parent bones
	var fail_shake_intensity := 0.0
	if _reload_fail_shake_timer > 0.0:
		_reload_fail_shake_timer = maxf(_reload_fail_shake_timer - delta, 0.0)
		fail_shake_intensity = _reload_fail_shake_peak * (_reload_fail_shake_timer / _reload_fail_shake_duration)

	var sp_pos_l := Vector3.ZERO
	var sp_pos_r := Vector3.ZERO
	var sp_rot_l := Vector3.ZERO
	var sp_rot_r := Vector3.ZERO
	var sp_brace := Vector3.ZERO
	if superpump_shake_intensity > 0.001 or fail_shake_intensity > 0.001:
		_superpump_shake_time += delta * superpump_shake_frequency
		var pulse := 0.85 + 0.15 * sin(_superpump_shake_time * 0.28)
		var amp_pos := (superpump_shake_pos_amplitude * superpump_shake_intensity + reload_fail_shake_pos_amplitude * fail_shake_intensity) * pulse
		var amp_rot := (superpump_shake_rot_amplitude * superpump_shake_intensity + reload_fail_shake_rot_amplitude * fail_shake_intensity) * pulse
		sp_pos_l = _sample_arm_shake(_superpump_shake_time, 0.0) * amp_pos
		sp_pos_r = _sample_arm_shake(_superpump_shake_time, 1.9) * amp_pos
		sp_rot_l = _sample_arm_shake(_superpump_shake_time * 1.07, 0.7) * amp_rot
		sp_rot_r = _sample_arm_shake(_superpump_shake_time * 1.07, 2.6) * amp_rot
		sp_brace = Vector3(0.0, -0.004, -0.006) * superpump_shake_intensity

	var sp_pop_rot := _superpump_release_pop
	var sp_pop_offset := Vector3(0.0, sp_pop_rot * 0.12, -sp_pop_rot * 0.35)
	_superpump_release_pop = lerpf(_superpump_release_pop, 0.0, _decay_factor(16.0, delta))

	var arm_tilt_x = current_tilt_x * arm_tilt_multiplier
	var arm_tilt_z = current_tilt_z * arm_tilt_multiplier
	var arm_tilt_basis = Basis.from_euler(Vector3(arm_tilt_x, 0.0, arm_tilt_z))

	for bone_name in ik_parent_bones:
		var bone_idx = skeleton.find_bone(bone_name)
		if bone_idx == -1:
			continue

		var shift_x = 0.0
		var shift_z = 0.0
		var shake_pos = sp_brace + sp_pop_offset
		if bone_name.ends_with(".L"):
			if current_tilt_z < 0.0:
				shift_x = -current_tilt_z * left_arm_inward_x_offset
			else:
				shift_x = current_tilt_z * left_arm_outward_x_offset
			shift_z = -current_tilt_x * left_arm_extra_z_offset
			shake_pos += sp_pos_l
		elif bone_name.ends_with(".R"):
			if current_tilt_z > 0.0:
				shift_x = -current_tilt_z * right_arm_inward_x_offset
			else:
				shift_x = current_tilt_z * right_arm_outward_x_offset
			shift_z = -current_tilt_x * right_arm_extra_z_offset
			shake_pos += sp_pos_r

		# Add the global bobbing offset so the IK hands bounce with the body
		var extra_shift = Vector3(shift_x, 0.0, shift_z) + current_global_bob_offset + shake_pos

		var pose = skeleton.get_bone_pose(bone_idx)
		var offset = pose.origin - pivot_pos
		var rotated_offset = arm_tilt_basis * offset
		pose.origin = pivot_pos + rotated_offset + extra_shift
		pose.basis = (arm_tilt_basis * pose.basis).orthonormalized()
		skeleton.set_bone_pose(bone_idx, pose)

	# Smoothly decay procedural shoulder recoil
	shoulder_recoil_pos = shoulder_recoil_pos.lerp(Vector3.ZERO, _decay_factor(shoulder_recoil_recovery_speed, delta))
	shoulder_recoil_rot = shoulder_recoil_rot.lerp(Vector3.ZERO, _decay_factor(shoulder_recoil_recovery_speed, delta))
	body_recoil_rot = lerpf(body_recoil_rot, 0.0, _decay_factor(body_recoil_recovery_speed, delta))

	# 1:1 Synchronized coupling: read 2D crosshair sway_offset to drive 3D shoulder bone sway
	var sway_pitch_offset = 0.0
	var sway_yaw_offset = 0.0
	var body_sway_pitch = 0.0
	var body_sway_yaw = 0.0
	if is_aiming and enable_shoulder_aim_sway:
		var crosshairs = get_tree().get_nodes_in_group("crosshair")
		if crosshairs.size() > 0 and is_instance_valid(crosshairs[0]):
			var ch = crosshairs[0]
			if "sway_offset" in ch:
				sway_pitch_offset = ch.sway_offset.y * arm_crosshair_coupling
				sway_yaw_offset = -ch.sway_offset.x * arm_crosshair_coupling
				# Body moves subtly with the arms (smaller fraction)
				body_sway_pitch = ch.sway_offset.y * body_sway_coupling
				body_sway_yaw = -ch.sway_offset.x * body_sway_coupling

	# Apply aim body sway + shoot knockback to DEF-spine.003
	var chest_idx = skeleton.find_bone("DEF-spine.003")
	if chest_idx != -1:
		var chest_pose = skeleton.get_bone_pose(chest_idx)
		var total_body_pitch = body_sway_pitch - body_recoil_rot
		if abs(total_body_pitch) > 0.0001 or abs(body_sway_yaw) > 0.0001:
			var body_basis = Basis.from_euler(Vector3(total_body_pitch, body_sway_yaw, 0.0))
			var chest_parent_idx = skeleton.get_bone_parent(chest_idx)
			if chest_parent_idx != -1:
				var parent_global = skeleton.get_bone_global_pose(chest_parent_idx)
				var local_body_basis = parent_global.basis.inverse() * body_basis * parent_global.basis
				chest_pose.basis = (local_body_basis * chest_pose.basis).orthonormalized()
			else:
				chest_pose.basis = (body_basis * chest_pose.basis).orthonormalized()
		skeleton.set_bone_pose(chest_idx, chest_pose)

	# 5. Apply translation shift, procedural recoil, and aim breathing sway to the actual shoulder bones
	for bone_name in ["ORG-shoulder.L", "ORG-shoulder.R"]:
		var bone_idx = skeleton.find_bone(bone_name)
		if bone_idx == -1:
			continue

		var pose = skeleton.get_bone_pose(bone_idx)
		
		var shift_x = 0.0
		var shift_z = 0.0
		var shake_pos = Vector3.ZERO
		var shake_rot = Vector3.ZERO
		var recoil_scale = 1.0
		if bone_name.ends_with(".L"):
			if current_tilt_z < 0.0:
				shift_x = -current_tilt_z * left_arm_inward_x_offset
			else:
				shift_x = current_tilt_z * left_arm_outward_x_offset
			shift_z = -current_tilt_x * left_arm_extra_z_offset
			shake_pos = sp_pos_l
			shake_rot = sp_rot_l
			recoil_scale = left_shoulder_recoil_scale
		elif bone_name.ends_with(".R"):
			if current_tilt_z > 0.0:
				shift_x = -current_tilt_z * right_arm_inward_x_offset
			else:
				shift_x = current_tilt_z * right_arm_outward_x_offset
			shift_z = -current_tilt_x * right_arm_extra_z_offset
			shake_pos = sp_pos_r
			shake_rot = sp_rot_r

		# Add procedural shoulder recoil to both arms (-Z backward knockback & upward -X pitch climb)
		if recoil_scale > 0.0:
			shift_z -= shoulder_recoil_pos.z * recoil_scale
			if abs(shoulder_recoil_rot.x) > 0.0001:
				var recoil_basis = Basis.from_euler(Vector3(-shoulder_recoil_rot.x * recoil_scale, 0.0, 0.0))
				pose.basis = (recoil_basis * pose.basis).orthonormalized()

		# Apply organic arm aim breathing sway to shoulder bones
		if is_aiming and enable_shoulder_aim_sway:
			var arm_sway_basis = Basis.from_euler(Vector3(sway_pitch_offset, sway_yaw_offset, 0.0))
			pose.basis = (arm_sway_basis * pose.basis).orthonormalized()

		if shake_rot.length_squared() > 0.000001 or sp_pop_rot > 0.0005:
			var shake_basis = Basis.from_euler(shake_rot + Vector3(sp_pop_rot, 0.0, 0.0))
			pose.basis = (shake_basis * pose.basis).orthonormalized()

		pose.origin += Vector3(shift_x, 0.0, shift_z) + shake_pos + sp_brace + sp_pop_offset
		skeleton.set_bone_pose(bone_idx, pose)


func _sample_arm_shake(t: float, phase: float) -> Vector3:
	return Vector3(
		sin(t * 1.13 + phase) * 0.65 + sin(t * 2.41 + phase * 1.7) * 0.35,
		sin(t * 1.47 + phase + 1.1) * 0.65 + sin(t * 2.83 + phase * 0.6) * 0.35,
		sin(t * 0.91 + phase + 2.3) * 0.65 + sin(t * 2.17 + phase * 1.3) * 0.35
	)


func _apply_tilt_to_group(skeleton: Skeleton3D, bone_names: Array[String], tilt_x: float, tilt_z: float, tilt_y: float = 0.0) -> void:
	# Create the tilt rotation in global space (Pitch, Yaw, Roll)
	var group_tilt_basis = Basis.from_euler(Vector3(tilt_x, tilt_y, tilt_z))
	for bone_name in bone_names:
		var bone_idx = skeleton.find_bone(bone_name)
		if bone_idx == -1:
			continue

		var pose = skeleton.get_bone_pose(bone_idx)
		var parent_idx = skeleton.get_bone_parent(bone_idx)
		
		var local_tilt_basis: Basis
		if parent_idx == -1:
			local_tilt_basis = group_tilt_basis
		else:
			var parent_global_pose = skeleton.get_bone_global_pose(parent_idx)
			# Convert the global tilt rotation into the bone's local space
			local_tilt_basis = parent_global_pose.basis.inverse() * group_tilt_basis * parent_global_pose.basis

		pose.basis = (local_tilt_basis * pose.basis).orthonormalized()
		skeleton.set_bone_pose(bone_idx, pose)
