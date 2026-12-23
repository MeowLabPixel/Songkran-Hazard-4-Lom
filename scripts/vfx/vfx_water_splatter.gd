class_name VFXWaterSplatter
extends Node3D

@export var auto_free_delay: float = 3.0
@export var auto_free_on_play: bool = true

@export_group("Metaballic Splash Runtime")
@export_range(0.0, 1.0, 0.05) var metaballic_scale_velocity_compensation: float = 1.0
@export var metaballic_ground_spread: float = 35.0
@export var metaballic_ground_height_offset: float = 0.25
@export var metaballic_ground_angle_strength: float = 1.5

@export_group("Metaballic Splash Ceiling Motion")
@export var metaballic_ceiling_spread: float = 45.0
@export var metaballic_ceiling_height_offset: float = 0.03
@export var metaballic_ceiling_velocity_min: float = 0.5
@export var metaballic_ceiling_velocity_max: float = 1.2
@export var metaballic_ceiling_gravity: Vector3 = Vector3(0, -6.0, 0)
@export var metaballic_ceiling_damping_min: float = 0.0
@export var metaballic_ceiling_damping_max: float = 0.0

@onready var bubble_small: GPUParticles3D = get_node_or_null("Bubble_Small")
@onready var sparks2: GPUParticles3D = get_node_or_null("Sparks2")
@onready var metaballic_splash: GPUParticles3D = get_node_or_null("MetaballicSplash")
var _owns_bubble_mat: bool = false
var _owns_sparks2_mat: bool = false
var _owns_metaballic_mat: bool = false
var _sparks2_base: Dictionary = {}
var _metaballic_base: Dictionary = {}
var _owned_subsplash_mats: Dictionary = {}
var _subsplash_bases: Dictionary = {}

const GROUND_SUBSPLASH_NAMES: Array[String] = [
	"DropletSplash_SubEmitter",
	"DropletSplash_SubEmitter2",
	"MetaballicGroundSplash_SubEmitter",
]

const SPLATTER_SCENE_PATH = "res://Jomp_Folder/VFX_Water/VFX2/vfx_water_splatter.tscn"
static var _cached_scene: PackedScene = null

static func _get_scene() -> PackedScene:
	if not _cached_scene:
		_cached_scene = load(SPLATTER_SCENE_PATH)
	return _cached_scene

static func spawn(tree: SceneTree, pos: Vector3, normal: Vector3 = Vector3.UP, is_player: bool = false, custom_scale: Vector3 = Vector3.ONE, is_crit: bool = false, is_weakpoint: bool = false, shot_dir: Vector3 = Vector3.ZERO) -> VFXWaterSplatter:
	if not tree or not tree.current_scene:
		return null
	var scene = _get_scene()
	if not scene:
		return null
	var instance = scene.instantiate() as VFXWaterSplatter
	if not instance:
		return null
	tree.current_scene.add_child(instance)
	instance.global_position = pos
	if normal.length_squared() > 0.01:
		var up = Vector3.UP if abs(normal.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
		instance.look_at(instance.global_position + normal, up)
	instance.scale = custom_scale
	instance.play(is_player, is_crit, is_weakpoint, shot_dir)
	return instance

func adjust_for_surface(custom_normal: Vector3 = Vector3.ZERO, shot_dir: Vector3 = Vector3.ZERO) -> void:
	var normal: Vector3
	if custom_normal.length_squared() > 0.01:
		normal = custom_normal.normalized()
	else:
		normal = -global_transform.basis.z.normalized()

	# Classify hit surface orientation
	var is_ground: bool = normal.y > 0.6
	var is_ceiling: bool = normal.y < -0.6

	_adjust_bubble_small(is_ground, is_ceiling)
	_adjust_sparks2(is_ceiling)
	_adjust_metaballic_splash(normal, is_ground, is_ceiling, shot_dir)
	_adjust_ground_subsplashes()

func _adjust_bubble_small(is_ground: bool, is_ceiling: bool) -> void:
	if not bubble_small or not is_instance_valid(bubble_small):
		bubble_small = get_node_or_null("Bubble_Small")
	if not bubble_small or not (bubble_small.process_material is ParticleProcessMaterial):
		return

	var mat: ParticleProcessMaterial
	if _owns_bubble_mat:
		mat = bubble_small.process_material as ParticleProcessMaterial
	else:
		mat = bubble_small.process_material.duplicate() as ParticleProcessMaterial
		if mat:
			_owns_bubble_mat = true
			bubble_small.process_material = mat
	if not mat:
		return

	mat.inherit_velocity_ratio = 0.0

	if is_ground:
		# Ground / floor splash: splash upward and radially in all 360-degree angles
		mat.direction = Vector3(0, 0, -1)
		mat.spread = 35.0
		mat.flatness = 0.0
		mat.emission_shape_offset = Vector3(0, 0, -0.5)
		mat.emission_sphere_radius = 0.05
		mat.initial_velocity_min = 3.0
		mat.initial_velocity_max = 4.0
		mat.gravity = Vector3(0, -7.0, 0)
	elif is_ceiling:
		# Ceiling / overhang hit: emit right at the hit spot (node z = -0.084 already clears ceiling) and fall naturally
		mat.direction = Vector3(0, 0, -1)
		mat.spread = 50.0
		mat.flatness = 0.0
		mat.emission_shape_offset = Vector3.ZERO
		mat.emission_sphere_radius = 0.05
		mat.initial_velocity_min = 0.8
		mat.initial_velocity_max = 1.8
		mat.gravity = Vector3(0, -6.0, 0)
	else:
		# Wall / Zombie / vertical splash: keep original upward spray along surface
		mat.direction = Vector3(0, 10, -1)
		mat.spread = 15.0
		mat.flatness = 0.36
		mat.emission_shape_offset = Vector3(0, 0, -0.3)
		mat.emission_sphere_radius = 0.3
		mat.initial_velocity_min = 5.0
		mat.initial_velocity_max = 6.0
		mat.gravity = Vector3(0, -8.0, 0)

	bubble_small.process_material = mat

func _adjust_sparks2(is_ceiling: bool) -> void:
	if not sparks2 or not is_instance_valid(sparks2):
		sparks2 = get_node_or_null("Sparks2")
	if not sparks2 or not (sparks2.process_material is ParticleProcessMaterial):
		return

	var mat: ParticleProcessMaterial
	if _owns_sparks2_mat:
		mat = sparks2.process_material as ParticleProcessMaterial
	else:
		mat = sparks2.process_material.duplicate() as ParticleProcessMaterial
		if mat:
			_owns_sparks2_mat = true
			sparks2.process_material = mat
	if not mat:
		return

	if _sparks2_base.is_empty():
		_sparks2_base = {
			"emission_shape_offset": mat.emission_shape_offset,
			"emission_sphere_radius": mat.emission_sphere_radius,
		}

	mat.inherit_velocity_ratio = 0.0

	if is_ceiling:
		# Emit right at the ceiling hit spot while keeping original Inspector velocity and gravity
		mat.emission_shape_offset = Vector3.ZERO
		mat.emission_sphere_radius = 0.05
	else:
		mat.emission_shape_offset = _sparks2_base["emission_shape_offset"]
		mat.emission_sphere_radius = _sparks2_base["emission_sphere_radius"]

	sparks2.process_material = mat

func _adjust_metaballic_splash(normal: Vector3, is_ground: bool, is_ceiling: bool, shot_dir: Vector3 = Vector3.ZERO) -> void:
	if not metaballic_splash or not is_instance_valid(metaballic_splash):
		metaballic_splash = get_node_or_null("MetaballicSplash")
	if not metaballic_splash or not (metaballic_splash.process_material is ParticleProcessMaterial):
		return

	var mat: ParticleProcessMaterial
	if _owns_metaballic_mat:
		mat = metaballic_splash.process_material as ParticleProcessMaterial
	else:
		mat = metaballic_splash.process_material.duplicate() as ParticleProcessMaterial
		if mat:
			_owns_metaballic_mat = true
			metaballic_splash.process_material = mat
	if not mat:
		return

	# Snapshot MetaballicSplash's Inspector ParticleProcessMaterial once as the source of truth
	if _metaballic_base.is_empty():
		_metaballic_base = {
			"direction": mat.direction,
			"spread": mat.spread,
			"flatness": mat.flatness,
			"emission_shape_offset": mat.emission_shape_offset,
			"emission_sphere_radius": mat.emission_sphere_radius,
			"initial_velocity_min": mat.initial_velocity_min,
			"initial_velocity_max": mat.initial_velocity_max,
			"gravity": mat.gravity,
			"damping_min": mat.damping_min,
			"damping_max": mat.damping_max,
		}

	var emitter_basis: Basis = metaballic_splash.global_transform.basis
	if is_zero_approx(emitter_basis.determinant()):
		return
	var inv_basis: Basis = emitter_basis.inverse()
	var ortho_basis: Basis = emitter_basis.orthonormalized()

	var base_dir: Vector3 = _metaballic_base["direction"]
	var base_offset: Vector3 = _metaballic_base["emission_shape_offset"]
	var up_w: float = base_dir.y
	var out_w: float = -base_dir.z
	var side_w: float = base_dir.x

	var world_dir: Vector3
	var desired_world_offset: Vector3
	var desired_vel_min: float
	var desired_vel_max: float

	if is_ground:
		# Ground / ramp: launch upward along surface normal + tilt by incoming shot angle
		world_dir = normal * maxf(absf(up_w), 1.0)
		if shot_dir.length_squared() > 0.0001 and not is_zero_approx(metaballic_ground_angle_strength):
			var back_proj: Vector3 = (-shot_dir.normalized()).slide(normal)
			world_dir += back_proj * (maxf(absf(out_w), 0.5) * metaballic_ground_angle_strength)

		desired_world_offset = normal * metaballic_ground_height_offset
		desired_vel_min = _metaballic_base["initial_velocity_min"]
		desired_vel_max = _metaballic_base["initial_velocity_max"]
		mat.spread = metaballic_ground_spread
		mat.flatness = 0.0
		mat.gravity = _metaballic_base["gravity"]
		mat.damping_min = _metaballic_base["damping_min"]
		mat.damping_max = _metaballic_base["damping_max"]
	elif is_ceiling:
		# Flat / sloped ceiling: detach cleanly below ceiling and fall naturally under gravity
		world_dir = normal
		if shot_dir.length_squared() > 0.0001:
			var back_proj: Vector3 = (-shot_dir.normalized()).slide(normal)
			world_dir += back_proj * 0.25

		desired_world_offset = normal * metaballic_ceiling_height_offset
		desired_vel_min = metaballic_ceiling_velocity_min
		desired_vel_max = metaballic_ceiling_velocity_max
		mat.spread = metaballic_ceiling_spread
		mat.flatness = 0.0
		mat.gravity = metaballic_ceiling_gravity
		mat.damping_min = metaballic_ceiling_damping_min
		mat.damping_max = metaballic_ceiling_damping_max
	else:
		# Wall / Enemy / vertical surface: match Inspector direction & motion 1:1 in world space
		world_dir = Vector3.UP * up_w + normal * out_w + ortho_basis.x * side_w
		if world_dir.length_squared() < 0.0001:
			world_dir = normal

		desired_world_offset = ortho_basis * base_offset
		desired_vel_min = _metaballic_base["initial_velocity_min"]
		desired_vel_max = _metaballic_base["initial_velocity_max"]
		mat.spread = _metaballic_base["spread"]
		mat.flatness = _metaballic_base["flatness"]
		mat.gravity = _metaballic_base["gravity"]
		mat.damping_min = _metaballic_base["damping_min"]
		mat.damping_max = _metaballic_base["damping_max"]

	# Convert world direction & offset to emitter-local space and compensate for impact_scale (e.g. 0.4)
	var local_dir_raw: Vector3 = inv_basis * world_dir
	var local_dir: Vector3 = local_dir_raw.normalized() if local_dir_raw.length_squared() > 0.00001 else Vector3(0, 0, -1)
	var axis_scale: float = maxf((emitter_basis * local_dir).length(), 0.001)
	var vel_scale_divisor: float = maxf(lerpf(1.0, axis_scale, metaballic_scale_velocity_compensation), 0.001)

	mat.direction = local_dir
	mat.initial_velocity_min = desired_vel_min / vel_scale_divisor
	mat.initial_velocity_max = desired_vel_max / vel_scale_divisor

	var comp_offset: Vector3 = inv_basis * desired_world_offset
	var uncomp_offset: Vector3 = ortho_basis.inverse() * desired_world_offset
	mat.emission_shape_offset = uncomp_offset.lerp(comp_offset, metaballic_scale_velocity_compensation)
	mat.emission_sphere_radius = _metaballic_base["emission_sphere_radius"]

	# Populate INSTANCE_CUSTOM.z via Godot's native GPU particle PRNG (constant per particle when anim_speed == 0)
	if is_zero_approx(mat.anim_speed_min) and is_zero_approx(mat.anim_speed_max) and is_zero_approx(mat.anim_offset_max):
		mat.anim_offset_min = 0.0
		mat.anim_offset_max = 1.0

	# Unique per-emission GPU instance seed without duplicating the shared ShaderMaterial
	metaballic_splash.set_instance_shader_parameter("instance_seed", randf_range(0.0, 1000.0))

	metaballic_splash.process_material = mat

func _adjust_ground_subsplashes() -> void:
	for node_name in GROUND_SUBSPLASH_NAMES:
		var emitter := find_child(node_name, true, false) as GPUParticles3D
		if not emitter or not (emitter.process_material is ParticleProcessMaterial):
			continue

		var mat: ParticleProcessMaterial
		if _owned_subsplash_mats.get(node_name, false):
			mat = emitter.process_material as ParticleProcessMaterial
		else:
			mat = emitter.process_material.duplicate() as ParticleProcessMaterial
			if mat:
				_owned_subsplash_mats[node_name] = true
				emitter.process_material = mat
		if not mat:
			continue

		if not _subsplash_bases.has(node_name):
			_subsplash_bases[node_name] = {
				"initial_velocity_min": mat.initial_velocity_min,
				"initial_velocity_max": mat.initial_velocity_max,
				"emission_shape_offset": mat.emission_shape_offset,
			}

		var base: Dictionary = _subsplash_bases[node_name]
		var emitter_basis: Basis = emitter.global_transform.basis
		if is_zero_approx(emitter_basis.determinant()):
			continue
		var inv_basis: Basis = emitter_basis.inverse()

		# Keep ground collision splash launch direction & vertical offset aligned to world UP
		var local_up_raw: Vector3 = inv_basis * Vector3.UP
		var local_up: Vector3 = local_up_raw.normalized() if local_up_raw.length_squared() > 0.00001 else Vector3.UP
		var axis_scale: float = maxf((emitter_basis * local_up).length(), 0.001)

		mat.direction = local_up
		mat.initial_velocity_min = base["initial_velocity_min"] / axis_scale
		mat.initial_velocity_max = base["initial_velocity_max"] / axis_scale

		var base_offset: Vector3 = base["emission_shape_offset"]
		if base_offset.length_squared() > 0.000001:
			mat.emission_shape_offset = inv_basis * (Vector3.UP * base_offset.y)

		emitter.process_material = mat

func play(is_player: bool = false, is_crit: bool = false, is_weakpoint: bool = false, shot_dir: Vector3 = Vector3.ZERO) -> void:
	if not is_inside_tree():
		return

	reset_physics_interpolation()

	# Adjust Bubble_Small, Sparks2, and MetaballicSplash particle materials based on surface & shot orientation
	adjust_for_surface(Vector3.ZERO, shot_dir)

	var crit_node = find_child("HitCore_Crit", true, false)
	var wind_node = find_child("Wind", true, false)
	var norm_nodes: Array = []
	for n_name in ["HitCore_Normal", "HitCore", "Hitsub"]:
		var found = find_child(n_name, true, false)
		if found:
			norm_nodes.append(found)

	# Collect any sub_emitter targets so they aren't directly emitted
	var sub_emitters: Array = []
	for p in find_children("*", "GPUParticles3D", true, false):
		if p is GPUParticles3D and p.sub_emitter != ^"":
			var target = p.get_node_or_null(p.sub_emitter)
			if target:
				sub_emitters.append(target)

	# Randomize per-shot GPU seed on sub-emitters using the metaballic splash shader
	for sub in sub_emitters:
		if sub is GPUParticles3D:
			var sm := sub.material_override as ShaderMaterial
			if sm and sm.shader and sm.shader.resource_path.ends_with("procedural_metaballic_splash.gdshader"):
				sub.set_instance_shader_parameter("instance_seed", randf_range(0.0, 1000.0))

	# Trigger all appropriate particles
	for child in find_children("*", "GPUParticles3D", true, false):
		if child is GPUParticles3D:
			if sub_emitters.has(child):
				continue

			# Crit vs Normal filtering
			if is_crit and norm_nodes.has(child):
				child.emitting = false
				if "visible" in child:
					child.visible = false
				continue
			elif not is_crit and (child == crit_node or (crit_node and crit_node.is_ancestor_of(child))):
				child.emitting = false
				if "visible" in child:
					child.visible = false
				continue
			elif child == wind_node or (wind_node and wind_node.is_ancestor_of(child)):
				if is_weakpoint:
					if "visible" in child:
						child.visible = true
					child.restart()
					child.emitting = true
				else:
					child.emitting = false
					if "visible" in child:
						child.visible = false
				continue

			if "visible" in child:
				child.visible = true
			child.restart()
			child.emitting = true

	# Trigger AnimationPlayers
	for ap in find_children("*", "AnimationPlayer", true, false):
		if ap is AnimationPlayer:
			var target_anim := ""
			if ap.has_animation("Muzzle"):
				target_anim = "Muzzle"
			elif ap.get_animation_list().size() > 0:
				target_anim = ap.get_animation_list()[0]
			if target_anim != "":
				ap.stop()
				ap.play(target_anim)
				ap.seek(0.0, true)

	if auto_free_on_play:
		var tree = get_tree()
		if tree:
			tree.create_timer(auto_free_delay, false).timeout.connect(func():
				if is_instance_valid(self):
					queue_free()
			)
