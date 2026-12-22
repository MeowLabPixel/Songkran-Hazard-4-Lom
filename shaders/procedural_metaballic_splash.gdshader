shader_type spatial;
render_mode unshaded, cull_disabled;

// Procedural Metaballic Splash
// Particle system in a shader that "clips" feathered particles to achieve a metaballic effect.
// Original shader by Ali (Alkaliii): https://godotshaders.com/shader/procedural-metaballic-splash/
// Adapted for Godot 4.8 Forward+ / D3D12 compatibility and GPU fragment performance.

/*
	Copyright 2025 Ali

	Permission is hereby granted, free of charge, to any person obtaining a copy of
	this software and associated documentation files (the "Software"), to deal in
	the Software without restriction, including without limitation the rights to use,
	copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the
	Software, and to permit persons to whom the Software is furnished to do so,
	subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY,
	WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
	CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
*/

/** Toggle Front Culling. Front face will not appear. */
uniform bool front_cull = false;

/** Toggle Back Culling. Back face will not appear. */
uniform bool back_cull = false;

/** Per-node random seed set via GeometryInstance3D.set_instance_shader_parameter() without duplicating material. */
instance uniform float instance_seed = 0.0;

group_uniforms animate;

/**
	* This value animates the shader as it changes when [param derive_progress] == 1.
	* Modify it with an animation player or edit it from gdScript with:
	[code]material.set_shader_parameter("progress", new_value)[/code]
*/
uniform float progress : hint_range(0.0, 1.0, 0.001) = 0.0;

/**
	* Different ways to drive the shader's animation.
	* <0> [enum Time], Shader animates with global [constant TIME]
	* <1> [enum Progress], Shader animates with [param progress]
	* <2> [enum Lifetime], Shader animates with particle lifetime, [member INSTANCE_CUSTOM.y]
*/
uniform int derive_progress : hint_enum("Time", "Progress", "Lifetime") = 1;

/**
	* Different ways to interpolate the shader's animation.
	* <0> [enum Custom Ease], Use by setting a [CurveTexture] in [param custom_ease]
	* <1> [enum Ease In], Exponential Ease In
	* <2> [enum Linear], Linear
	* <3> [enum Ease Out], Exponential Ease Out
	* <4> [enum Ease In Out], Exponential Ease In and Out
*/
uniform int ease_progress : hint_enum("Custom Ease", "Ease In", "Linear", "Ease Out", "Ease In Out") = 2;

/**
	* Set a [CurveTexture] here and change [param ease_progress] to 0.
	* The shader will sample the texture red channel to interpolate the animation.
*/
uniform sampler2D custom_ease : hint_default_white, filter_linear, repeat_disable;

/** Modifies animation length when [param derive_progress] == 0 */
uniform float time_scale : hint_range(0.0, 8.0, 0.01) = 1.0;

group_uniforms colorize;

/**
	* Shade the shader! This setting changes gray values for gradient mapping.
	* <0> [enum Flat], Shader will be a single color and will not graduate.
	* <1> [enum Faux], Shader will sorta graduate, Edges will be darker.
	* <2> [enum Faux8], Like previous, Edges will be even darker. [code]pow(Faux,8.0)[/code]
	* <3> [enum Faux32], Like previous, Edges will be dark. [code]pow(Faux,32.0)[/code]
	* <4> [enum Faux64], Like previous, Edges will be really dark. [code]pow(Faux,64.0)[/code]
	* <5> [enum Faux256], Like previous, Edges will be [b]very dark[/b]. [code]pow(Faux,256.0)[/code]
*/
uniform int shading : hint_enum("Flat", "Faux", "Faux8", "Faux32", "Faux64", "Faux256") = 0;

/**
	* Color the shader with gradient mapping!
	Set a [GradientTexture1D] here to sample from by gray value.
	By default the right-most color value will be used when [param shading] == 0
*/
uniform sampler2D color_gradient : source_color, hint_default_white, repeat_disable;

/** This value will shift how the shader samples [param color_gradient]. */
uniform float shift_gradient : hint_range(-1.0, 1.0, 0.1) = 0.0;

/** This value will shift how the shader samples [param color_gradient], when interpolation is 'finished'. */
uniform float final_shift_gradient : hint_range(-1.0, 1.0, 0.1) = 0.0;

/**
	* Control how the shader interpolates [param shift_gradient].
	<0> [enum No], Shader will not interpolate shift gradient.
	<1> [enum Progress], Shader will interpolate shift gradient using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate shift gradient using specified [b]generic curve[/b].
*/
uniform int ease_shift_gradient : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/**
	* This value will make the shader glow/darken.
	Works best when [member WorldEnvironment.Glow] is enabled.
*/
uniform float emission_intensity : hint_range(0.1, 16.0, 0.1) = 1.0;

/**
	* This value will posterize the shading resulting in value bands.
	A zero value will disable the calculation.
	A higher value will result in [i]less[/i] banding.
*/
uniform int chunky_color : hint_range(0, 100, 1) = 0;

group_uniforms colorize.iridescence;

/**
	* Control how the shader applies an iridescence effect to the image.
	<0> [enum No], Shader will not apply iridescence.
	<1> [enum Step], Shader will apply effect with hard edge.
	<2> [enum Smoothstep], Shader will apply effect with a soft edge.
	<3> [enum ValueStep], Shader will apply effect with a hard edge as a multiplier.
	<4> [enum ValueSmoothstep], Shader will apply effect with a soft edge as a multiplier.
*/
uniform int apply_iridescence : hint_enum("No", "Step", "Smoothstep", "ValueStep", "ValueSmoothstep") = 0;

/**
	* Control the features of the iridescence effect.
	X: Rainbow Brightness (sorta)
	Y: Edge 1 (Used in Step and Smoothstep)
	Z: Edge 2 (Used in Smoothstep)
	W: Polar repetition scale

	* Tips:
	While [param apply_iridescence] in [2,4] you can make Edge 1 greater than Edge 2 to have the effect begin from the inside.
*/
uniform vec4 iridescence = vec4(0.0, 0.1, 0.25, 0.0);

/** Effect band size. */
uniform float iridescence_size = 0.2;

/** Effect animation speed. This effect is driven by global time, [constant TIME]. */
uniform float iridescence_time_scale = 1.0;

group_uniforms colorize.chromatic_aberration;
// Note: Very heavy on performance.

/**
	* Control how the shader applies a chromatic aberration effect to the image.
	Warn (!), Very heavy on performance!
	<0> [enum No], Shader will not apply chromatic aberration.
	<1> [enum Linear], Shader will apply effect in a linear fashion.
	<2> [enum Radial], Shader will apply effect in a radial manner.
	<3> [enum Twist], Shader will apply effect with a twist.
*/
uniform int apply_chroma : hint_enum("No", "Linear", "Radial", "Twist") = 0;

/** Number of samples used to produce chroma effect. (More samples results in a smoother effect) */
uniform int chroma_samples : hint_range(0, 10, 2) = 0;

/** Distance between samples in effect. */
uniform vec2 chroma_offset = vec2(0.01);

group_uniforms particle_options;

/** Number of particles used in the effect. Less is usually more. */
uniform int particles : hint_range(0, 100, 1) = 25;

/** Size of the particles in the system. (Diameter) */
uniform float particle_size : hint_range(0.0, 1.0, 0.001) = 0.05;

/**
	* Set a [CurveTexture] here to change the particle size as the shader animates.
	[code]size_curve.r@animation_state * particle_size[/code]
*/
uniform sampler2D size_curve : hint_default_white, filter_linear, repeat_disable;

/**
	* Randomize particle sizes within this range.
	[code]mix(randomize_size.xy, rand(particle_index))[/code]
*/
uniform vec2 randomize_size = vec2(1.0);

/** Control how "soft" the particles are. Influences metaball behaviour. */
uniform float particle_feather : hint_range(0.0, 1.0, 0.001) = 0.05;

/**
	* Set a [CurveTexture] here to change the particle softness as the shader animates.
	[code]feather_curve.r@animation_state * particle_feather[/code]
*/
uniform sampler2D feather_curve : hint_default_white, filter_linear, repeat_disable;

/**
	* Randomize particle softness within this range.
	[code]mix(randomize_feather.xy, rand(particle_index))[/code]
*/
uniform vec2 randomize_feather = vec2(1.0);

/** Factor particle distance from (0,0) into its appearance. */
uniform float factor_distance : hint_range(0.0, 1.0, 0.1) = 0.0;

/**
	* Control how distance is factored into particle appearance.
	X: Particles closer to (0,0) than X will not be impacted at all by [param factor_distance]
	Y: Particles farther from (0,0) than Y will be maximally impacted by [param factor_distance]
*/
uniform vec2 distance_edges = vec2(0.0, 0.5);

group_uniforms particle_options.trail_options;

/** Add a faux trail to each particle. Not dynamically calculated. */
uniform int use_trail : hint_enum("No", "Yes") = 0;

/** Length of the trail. Can be interpolated between X and Y with [param ease_trail_length] */
uniform vec2 trail_length = vec2(1.0, 0.0);

/**
	* Control how the shader interpolates [param trail_length].
	<0> [enum No], Shader will not interpolate trail length.
	<1> [enum Progress], Shader will interpolate trail length using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate trail length using specified [b]generic curve[/b].
*/
uniform int ease_trail_length : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/** Width of the trail. Can be interpolated between X and Y with [param ease_trail_width] */
uniform vec2 trail_width = vec2(0.1, 0.0);

/**
	* Control how the shader interpolates [param trail_width].
	<0> [enum No], Shader will not interpolate trail width.
	<1> [enum Progress], Shader will interpolate trail width using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate trail width using specified [b]generic curve[/b].
*/
uniform int ease_trail_width : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/** Factor parent particle distance from (0,0) into trail appearance. */
uniform bool trail_factor_distance = false;

group_uniforms system;

/** Where the particle starts randomized with particle index and relative to [param emission_dir]. */
uniform float initial_particle_position = 0.02;

/** Toggle whether particles can appear on the "other side" of [param particle_origin]. */
uniform bool maintain_ip_domain = false;

/**
	* Initial particle velocity randomized with particle index.
	* Intended to influence particles at the beginning of the animation.
	* Can be interpolated with [param ease_ipv]
*/
uniform float initial_particle_velocity = 1.0;

/**
	* Control how the shader interpolates [param initial_particle_velocity].
	<0> [enum No], Shader will not interpolate.
	<1> [enum Progress], Shader will interpolate using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate using specified [b]generic curve[/b].
*/
uniform int ease_ipv : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/**
	* Control how the shader produces random values.
	<0> [enum BoSh] fract(sin(dot())) as described in the Book of Shaders
	<1> [enum Sinless] fract() & dot() then fract(), an implementation by Dave Hoskins.
*/
uniform int randomness : hint_enum("BoSh", "Sinless") = 0;

/** Offset the randomness, the possibilities are finite, but varied! */
uniform int randomness_seed = 0;

/** Offset the randomness using particle index, [member INSTANCE_ID]. */
uniform int index_shift_randomness : hint_enum("No", "Yes") = 0;

group_uniforms system.emission;

/** Initial direction of particles, relative to a particle's [b]axis rotation[/b]. */
uniform vec2 emission_dir = vec2(0.0, 1.0);

/** Particles will be emitted with an axis rotation (in degrees) in between the negative and positive value here. */
uniform float emission_spread : hint_range(0.0, 180.0, 0.1) = 180.0;

/** Position particles start from. In this context, (0,0) is the center of the UV. */
uniform vec2 particle_origin = vec2(0.0);

/**
	* Particle velocity is influenced by this value over time.
	* Can be interpolated between XY and ZW with [param acceleration_curve].
	XY: Initial acceleration.
	ZW: Final acceleration.
*/
uniform vec4 acceleration = vec4(0.0, 1.0, 0.0, 1.0);

/**
	* Set a [CurveTexture] here to interpolate acceleration as the shader animates.
	Note, acceleration is kinda quirky. Try 0 -> 0.5 instead of 0 -> 1 on the Y.
*/
uniform sampler2D acceleration_curve : hint_default_black, filter_linear, repeat_disable;

group_uniforms blobby;

/** Metaballic threshold. Intended to control how gooey particles are in combination with [param particle_feather]. */
uniform float blob_step : hint_range(0.0, 1.0, 0.001) = 0.5;

/**
	* Control how [param particle_feather] falls off.
	<0> [enum Linear]
	<1> [enum Hermite], Feather falloff using Hermite (Smoothstep) interpolation.
	<2> [enum Cubic]
	<3> [enum Cosine]
	<4> [enum Custom], Feather falloff using curve defined in [param custom_feather_interp].
*/
uniform int feather_interpolation : hint_enum("Linear", "Hermite", "Cubic", "Cosine", "Custom") = 1;

/** Additional values to control [param feather_interpolation], when it is set to [enum Cubic]. */
uniform vec2 feather_cubic_handles = vec2(0.0, 1.0);

/**
	* Set a [CurveTexture] here to define [param particle_feather] falloff.
	* This only works when [param feather_interpolation] == 4.
	Note, a wavy line works well here.
*/
uniform sampler2D custom_feather_interp : hint_default_black, filter_linear, repeat_disable;

group_uniforms overlay;

/**
	* Control the addition of textures on top of the image.
	<0> [enum No], Do not overlay.
	<1> [enum A*B*M], Overlays textures [b]A[/b], [b]B[/b], and [b]M[/b] on top after multiplying them together.
	<2> [enum A&B*M], Overlays textures [b]A[/b], [b]B[/b], and [b]M[/b] on top after mixing [b]A[/b] and [b]B[/b] and multiplying the result by [b]M[/b].
	<3> [enum A*B], Overlays textures [b]A[/b] & [b]B[/b] on top after multiplying them together.
	<4> [enum A&B], Overlays textures [b]A[/b] & [b]B[/b] on top after mixing them together.
	<5>,<6>,<7> [enum N], Overlays specified texture on its own.
*/
uniform int enable_overlay : hint_enum("No", "A*B*M", "A&B*M", "A*B", "A&B", "A", "B", "M") = 0;

/** Strength of the overlayed textures. */
uniform float overlay_str : hint_range(-3.0, 3.0, 0.001) = 1.0;

/** Set a texture here to use as an overlay. */
uniform sampler2D overlay_a : source_color, hint_default_white, filter_linear;

/**
	* Polarizes overlay A. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_overlay_a = vec4(0.5, 0.5, 0.6, 0.0);

/**
	* Animates overlay A.
	XY: Scroll Direction.
	Z: Floor animation (Display rate).
	W: Animation Driver (0: None, 1: Time, 2: Progress, 3,4,5,6: gcN)
*/
uniform vec4 animate_overlay_a = vec4(0.0);

/** Set a texture here to use as an overlay. */
uniform sampler2D overlay_b : source_color, hint_default_white, filter_linear;

/**
	* Polarizes overlay B. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_overlay_b = vec4(0.5, 0.5, 0.6, 0.0);

/**
	* Animates overlay B.
	XY: Scroll Direction.
	Z: Floor animation (Display rate).
	W: Animation Driver (0: None, 1: Time, 2: Progress, 3,4,5,6: gcN)
*/
uniform vec4 animate_overlay_b = vec4(0.0);

/** Set a texture here to use as an overlay mask. */
uniform sampler2D overlay_mask : source_color, hint_default_white, filter_linear;

/**
	* Polarizes overlay mask. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_overlay_mask = vec4(0.5, 0.5, 0.6, 0.0);

/** Tweak overlay sharpness: [code]pow(N, sharpen_oabm.n)[/code] */
uniform vec3 sharpen_oabm = vec3(1.0);

/** Tweak overlay blending. */
uniform vec4 mix_oabm = vec4(vec3(1.0), 0.5);

/** Offset A,B sample using particle index, [member INSTANCE_ID]. */
uniform int index_shift_overlay_texture : hint_enum("No", "Yes") = 0;

group_uniforms distortion;

/**
	* Strength of fisheye distortion.
	* Can be interpolated between X and Y with [param ease_fisheye]
*/
uniform vec2 fisheye = vec2(1.0, 0.0);

/**
	* Control how the shader interpolates [param fisheye].
	<0> [enum No], Shader will not interpolate.
	<1> [enum Progress], Shader will interpolate using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate using specified [b]generic curve[/b].
*/
uniform int ease_fisheye : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/** Origin of fisheye distortion. */
uniform vec2 fisheye_origin = vec2(0.5);

/** UV is multiplied by this value, use it to zoom the image in or out. */
uniform vec2 uv_scale = vec2(1.0);

/** Amount (in degrees) to rotate the UV by. */
uniform float uv_rot : hint_range(-360.0, 360.0, 0.01) = 0.0;

group_uniforms distortion.texture_distortion;

/**
	* Control the distortion of UVs using textures.
	<0> [enum No], Do not distort.
	<1> [enum A*B*M], Distorts using textures [b]A[/b], [b]B[/b], and [b]M[/b] after multiplying them together.
	<2> [enum A&B*M], Distorts using textures [b]A[/b], [b]B[/b], and [b]M[/b] after mixing [b]A[/b] and [b]B[/b] and multiplying by [b]M[/b].
	<3> [enum A*B], Distorts using textures [b]A[/b] & [b]B[/b] after multiplying them together.
	<4> [enum A&B], Distorts using textures [b]A[/b] & [b]B[/b] after mixing them together.
	<5>,<6>,<7> [enum N], Distorts using specified texture on its own.
*/
uniform int enable_texture_distortion : hint_enum("No", "A*B*M", "A&B*M", "A*B", "A&B", "A", "B", "M") = 0;

/** Offsets original UV to counteract distortion offsetting. */
uniform float distortion_fix = 2.0;

/** Strength of the texture distortion. */
uniform float txdistort_str : hint_range(-3.0, 3.0, 0.001) = 1.0;

/** Set a texture here to use for distortion. */
uniform sampler2D txdistort_a : source_color, hint_default_white, filter_linear;

/**
	* Polarizes tx Distort A. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_txdist_a = vec4(0.5, 0.5, 0.6, 0.0);

/**
	* Animates tx Distort A.
	XY: Scroll Direction.
	Z: Floor animation (Display rate).
	W: Animation Driver (0: None, 1: Time, 2: Progress, 3,4,5,6: gcN)
*/
uniform vec4 animate_txdist_a = vec4(0.0);

/** Set a texture here to use for distortion. */
uniform sampler2D txdistort_b : source_color, hint_default_white, filter_linear;

/**
	* Polarizes tx Distort B. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_txdist_b = vec4(0.5, 0.5, 0.6, 0.0);

/**
	* Animates tx Distort B.
	XY: Scroll Direction.
	Z: Floor animation (Display rate).
	W: Animation Driver (0: None, 1: Time, 2: Progress, 3,4,5,6: gcN)
*/
uniform vec4 animate_txdist_b = vec4(0.0);

/** Set a texture here to use as a distortion mask. */
uniform sampler2D txdistort_mask : source_color, hint_default_white, filter_linear;

/**
	* Polarizes distortion mask. (Polar Coordinates)
	XY: Polar center.
	Z: Polar zoom.
	W: Polar repetition.
*/
uniform vec4 polarize_txdist_mask = vec4(0.5, 0.5, 0.6, 0.0);

/** Tweak distortion sharpness: [code]pow(N, sharpen_dabm.n)[/code] */
uniform vec3 sharpen_dabm = vec3(1.0);

/** Tweak texture distortion blending. */
uniform vec4 mix_dabm = vec4(vec3(1.0), 0.5);

/** Offset A,B sample using particle index, [member INSTANCE_ID]. */
uniform int index_shift_distort_texture : hint_enum("No", "Yes") = 0;

group_uniforms dissolve;

/**
	* Control how the shader dissolves the image.
	<0> [enum No], Shader will not dissolve.
	<1> [enum Step], Shader dissolves with a hard edge.
	<2> [enum Smoothstep], Shader dissolves with a soft edge.
*/
uniform int alpha_dissolve : hint_enum("No", "Step", "Smoothstep") = 0;

/**
	* Control how the shader interpolates the dissolving effect.
	<0> [enum Progress], Interpolate with progress.
	<1>,<2>,<3>,<4> [enum gcN], Interpolate with a [b]generic curve[/b].
*/
uniform int ease_alpha_dissolve : hint_enum("Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/**
	* Control the alpha values the shader eases between.
	The difference between X and Y in this value should match [param blob_step] or be less than it.
*/
uniform vec2 alpha_edge = vec2(0.9, 1.0);

group_uniforms dissolve.proximity_fade;

/** Shader will fade when specified distance away from something in depth buffer. */
uniform float proximity_fade_distance = 0.0;

/** Adds faux depth to the proximity fade calculation. */
uniform float proximity_fade_offset = 0.9;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

/** How to calculate the faux depth, see [param shading]. */
uniform int pf_offset_calculation : hint_range(0, 5, 1) = 3;

group_uniforms vertex;

/**
	* Control how the mesh follows the camera.
	<0> [enum No], Mesh will not billboard.
	<1> [enum Yes], Mesh will billboard.
	<2> [enum Y], Mesh will billboard on the Y axis.
	<3> [enum Local Y], Mesh will billboard on its local Y axis.
*/
uniform int billboard : hint_enum("No", "Yes", "Y", "Local Y") = 0;

/** Move the mesh towards or away from the camera. */
uniform float camera_offset = 0.0;

/** Offset the mesh from its center point. */
uniform vec3 mesh_offset = vec3(0.0);

/** Offset the mesh from its center point, when interpolation is 'finished'. */
uniform vec3 final_mesh_offset = vec3(0.0);

/**
	* Control how the shader interpolates between [param mesh_offset] and [param final_mesh_offset].
	<0> [enum No], Shader will not interpolate.
	<1> [enum Progress], Shader will interpolate using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate using specified [b]generic curve[/b].
*/
uniform int ease_mesh_offset : hint_enum("No", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

/** Randomly rotate mesh using particle index, [member INSTANCE_ID]. */
uniform vec3 index_rand_mesh_rot = vec3(0.0);

/** Controls whether [param index_rand_mesh_rot] uses [0, 1] instead of [-1, 1]. */
uniform bool maintain_irm_domain = false;

/** Rotate the mesh the shader is applied to in XYZ axis by the specified amount in degrees. */
uniform vec3 mesh_rotation = vec3(0.0);

/**
	* Control how the shader drives rotation.
	<0> [enum Nothing], Shader will not interpolate.
	<1> [enum Time], Shader will drive using global time, [constant TIME].
	<2> [enum Progress], Shader will drive using progress, [param progress].
*/
uniform int animate_mesh_rot_with : hint_enum("Nothing", "Time", "Progress") = 0;

/** Speed mesh will rotate with on axis. */
uniform vec3 animate_mesh_rotation = vec3(0.0);

/** Set a texture here to use when displacing vertices. */
uniform sampler2D vertex_displacement_mask : hint_default_black;

/** How much vertices are displaced on each axis. */
uniform vec3 vertex_displacement_str = vec3(0.0);

/** How much vertices are displaced on each axis, when interpolation is 'finished'. */
uniform vec3 final_vertex_displacement_str = vec3(1.0);

/**
	* Control how the shader interpolates between [param vertex_displacement_str] and [param final_vertex_displacement_str].
	<0> [enum No], Shader will not interpolate.
	<1> [enum Progress], Shader will interpolate using progress.
	<2>,<3>,<4>,<5> [enum gcN], Shader will interpolate using specified [b]generic curve[/b].
*/
uniform int ease_vert_disp_str_with : hint_enum("Nothing", "Time", "Progress", "gcA", "gcB", "gcC", "gcD") = 0;

group_uniforms curves;

/** Set a curve texture here to define a new interpolation based on [param derive_progress]. */
uniform sampler2D generic_curve_A : hint_default_black, filter_linear, repeat_disable;

/** Set a curve texture here to define a new interpolation based on [param derive_progress]. */
uniform sampler2D generic_curve_B : hint_default_black, filter_linear, repeat_disable;

/** Set a curve texture here to define a new interpolation based on [param derive_progress]. */
uniform sampler2D generic_curve_C : hint_default_black, filter_linear, repeat_disable;

/** Set a curve texture here to define a new interpolation based on [param derive_progress]. */
uniform sampler2D generic_curve_D : hint_default_black, filter_linear, repeat_disable;

varying float LIFETIME;
varying float INDEX;
varying flat int pid;
varying flat float pseed;

float safe_smoothstep(float e0, float e1, float x) {
	if (abs(e1 - e0) < 0.00001) {
		return step(e0, x);
	}
	if (e0 > e1) {
		return 1.0 - smoothstep(e1, e0, x);
	}
	return smoothstep(e0, e1, x);
}

float random(vec2 uv) {
	float seed = float(randomness_seed) / PI + pseed;
	switch (randomness) {
		case 1: {
			// https://www.shadertoy.com/view/4djSRW
			vec3 p3 = fract(vec3(uv.xyx + vec3(seed * 1.37, seed * 2.91, seed * 0.73)) * 0.1031);
			p3 += dot(p3, p3.yzx + 33.33);
			return fract((p3.x + p3.y) * p3.z + seed);
		}
		default:
			return fract(sin(dot(uv + vec2(seed * 1.37, seed * 2.91), vec2(12.9898, 78.233))) * 43758.5453123);
	}
}

float grayscale(vec3 rgb, int type) {
	if (type == 1) {
		return (rgb.r + rgb.g + rgb.b) / 3.0;
	}
	const vec3 weights = vec3(0.299, 0.587, 0.114);
	return dot(rgb, weights);
}

float remap(float value, vec2 original, vec2 new_range) {
	return original.y + (value - original.x) * (new_range.y - original.y) / (new_range.x - original.x);
}

vec2 spherize(vec2 uv, vec2 center, float strength, vec2 offset) {
	// https://godotshaders.com/shader/uv-spherize/
	vec2 delta = uv - center;
	float delta2 = dot(delta, delta);
	float delta4 = delta2 * delta2;
	vec2 delta_offset = vec2(delta4) * strength;
	return uv + (delta * delta_offset) + offset;
}

vec2 polar_coordinates(vec2 uv, vec2 center, float zoomm, float repeat) {
	vec2 dir = uv - center;
	float radius = length(dir) * 2.0;
	float angle = atan(dir.y, dir.x) * (1.0 / (3.1416 * 2.0));
	return mod(vec2(radius * zoomm, angle * repeat), 1.0);
}

float customstep(sampler2D interp, float edge0, float edge1, float value) {
	float denom = max(edge1 - edge0, 0.00001);
	float t = clamp((value - edge0) / denom, 0.0, 1.0);
	return texture(interp, vec2(t, 0.0)).r;
}

float cosinestep(float edge0, float edge1, float value) {
	float v2 = (1.0 - cos(value * PI) / 2.0);
	return mix(edge0, edge1, v2);
}

float cubicstep(float edge0, float edge1, vec2 handles, float value) {
	float v2 = value * value;
	float a0 = handles.y - edge1 - handles.x + edge0;
	float a1 = handles.x - edge0 - a0;
	float a2 = edge1 - handles.x;
	float a3 = edge0;
	return (a0 * value * v2 + a1 * v2 + a2 * value + a3);
}

vec2 scale_uv(vec2 uv, float x, float y) {
	mat2 scalee = mat2(vec2(x, 0.0), vec2(0.0, y));
	uv -= 0.5;
	uv = uv * scalee;
	uv += 0.5;
	return uv;
}

vec2 rotate(vec2 uv, vec2 pivot, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	mat2 rotation = mat2(vec2(s, -c), vec2(c, s));
	uv -= pivot;
	uv = uv * rotation;
	uv += pivot;
	return uv;
}

mat3 rotateX(float theta) {
	float cosa = cos(theta);
	float sina = sin(theta);
	return mat3(
		vec3(1.0, 0.0, 0.0),
		vec3(0.0, cosa, -sina),
		vec3(0.0, sina, cosa)
	);
}

mat3 rotateY(float theta) {
	float cosa = cos(theta);
	float sina = sin(theta);
	return mat3(
		vec3(cosa, 0.0, sina),
		vec3(0.0, 1.0, 0.0),
		vec3(-sina, 0.0, cosa)
	);
}

mat3 rotateZ(float theta) {
	float cosa = cos(theta);
	float sina = sin(theta);
	return mat3(
		vec3(cosa, -sina, 0.0),
		vec3(sina, cosa, 0.0),
		vec3(0.0, 0.0, 1.0)
	);
}

float easeInOutExpo(float x) {
	if (x <= 0.0) { return 0.0; }
	if (x >= 1.0) { return 1.0; }
	if (x < 0.5) { return pow(2.0, 20.0 * x - 10.0) / 2.0; }
	return (2.0 - pow(2.0, -20.0 * x + 10.0)) / 2.0;
}

float get_progress() {
	float p;
	if (derive_progress == 2) {
		p = LIFETIME;
	} else if (derive_progress == 0) {
		p = mod(TIME * time_scale, 1.0);
	} else {
		p = progress;
	}

	if (ease_progress == 4) { return easeInOutExpo(p); }
	if (ease_progress == 0) { return texture(custom_ease, vec2(p, 0.0)).r; }
	if (ease_progress == 3) { return 1.0 - pow(2.0, -10.0 * p); }
	if (ease_progress == 1) { return pow(2.0, 10.0 * p - 10.0); }
	return p;
}

float get_eased_valuef_prog(sampler2D ease, float init, float final_val, float prog) {
	float sample_val = texture(ease, vec2(prog, 0.0)).r;
	return mix(init, final_val, sample_val);
}

vec2 get_eased_valuev2_prog(sampler2D ease, vec2 init, vec2 final_val, float prog) {
	float sample_val = texture(ease, vec2(prog, 0.0)).r;
	return mix(init, final_val, sample_val);
}

vec3 get_eased_valuev3_prog(sampler2D ease, vec3 init, vec3 final_val, float prog) {
	float sample_val = texture(ease, vec2(prog, 0.0)).r;
	return mix(init, final_val, sample_val);
}

vec2 get_emission_dir_prog(float prog, vec2 norm_dir) {
	switch (ease_ipv) {
		case 1: return norm_dir * prog;
		case 2: return get_eased_valuev2_prog(generic_curve_A, norm_dir, vec2(0.0), prog);
		case 3: return get_eased_valuev2_prog(generic_curve_B, norm_dir, vec2(0.0), prog);
		case 4: return get_eased_valuev2_prog(generic_curve_C, norm_dir, vec2(0.0), prog);
		case 5: return get_eased_valuev2_prog(generic_curve_D, norm_dir, vec2(0.0), prog);
		default: return norm_dir;
	}
}

float circle(vec2 uv, float radius, float feather) {
	float d = length(uv - vec2(0.5));
	float safe_feather = max(feather, 0.00001);
	switch (feather_interpolation) {
		case 0: return mix(radius, radius + feather, d);
		case 2: return cubicstep(radius, radius + feather, feather_cubic_handles, d);
		case 3: return cosinestep(radius, radius + feather, d);
		case 4: return customstep(custom_feather_interp, radius, radius + safe_feather, d);
		default: return smoothstep(radius, radius + safe_feather, d);
	}
}

float sdSegment(vec2 p, vec2 a, vec2 b, float feather) {
	p += 0.5;
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
	float d = length(pa - ba * h);
	return clamp(smoothstep(0.0, max(feather, 0.00001), d), 0.0, 1.0);
}

vec3 get_mesh_offset(float prog) {
	switch (ease_mesh_offset) {
		case 1: return mix(mesh_offset, final_mesh_offset, prog);
		case 2: return get_eased_valuev3_prog(generic_curve_A, mesh_offset, final_mesh_offset, prog);
		case 3: return get_eased_valuev3_prog(generic_curve_B, mesh_offset, final_mesh_offset, prog);
		case 4: return get_eased_valuev3_prog(generic_curve_C, mesh_offset, final_mesh_offset, prog);
		case 5: return get_eased_valuev3_prog(generic_curve_D, mesh_offset, final_mesh_offset, prog);
		default: return mesh_offset;
	}
}

vec3 get_vertex_disp_amt(float prog) {
	switch (ease_vert_disp_str_with) {
		case 1: return mix(vertex_displacement_str, final_vertex_displacement_str, prog);
		case 2: return get_eased_valuev3_prog(generic_curve_A, vertex_displacement_str, final_vertex_displacement_str, prog);
		case 3: return get_eased_valuev3_prog(generic_curve_B, vertex_displacement_str, final_vertex_displacement_str, prog);
		case 4: return get_eased_valuev3_prog(generic_curve_C, vertex_displacement_str, final_vertex_displacement_str, prog);
		case 5: return get_eased_valuev3_prog(generic_curve_D, vertex_displacement_str, final_vertex_displacement_str, prog);
		default: return vertex_displacement_str;
	}
}

vec3 get_animated_mesh_rotation(float prog) {
	switch (animate_mesh_rot_with) {
		case 1: return radians(animate_mesh_rotation) * TIME;
		case 2: return radians(animate_mesh_rotation) * prog;
		default: return vec3(0.0);
	}
}

void vertex() {
	LIFETIME = INSTANCE_CUSTOM.y;
	INDEX = float(INSTANCE_ID);
	pid = int(INDEX);
	pseed = instance_seed + INSTANCE_CUSTOM.z * 137.508 + (index_shift_randomness == 1 ? float(pid) * 19.31 : 0.0);

	float prog = get_progress();
	float r = random(vec2(float(pid) + 1.13, pseed + 2.71));
	float r2 = (r - 0.5) * 2.0;

	VERTEX += get_mesh_offset(prog);
	VERTEX += texture(vertex_displacement_mask, UV).r * get_vertex_disp_amt(prog);

	vec3 rot_rand = radians(index_rand_mesh_rot) * (maintain_irm_domain ? r : r2);
	vec3 rotation_offset = radians(mesh_rotation) + get_animated_mesh_rotation(prog) + rot_rand;

	mat3 rotation_matrix = rotateX(rotation_offset.x) * rotateY(rotation_offset.y) * rotateZ(rotation_offset.z);
	VERTEX *= rotation_matrix;
	NORMAL *= rotation_matrix;

	if (billboard == 1) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	} else if (billboard == 2) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]
		);
	} else if (billboard == 3) {
		vec3 local_up = normalize(MODEL_MATRIX[1].xyz);
		vec4 ax = vec4(normalize(cross(local_up, INV_VIEW_MATRIX[2].xyz)), 0.0);
		vec4 ay = vec4(local_up, 0.0);
		vec4 az = vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, local_up)), 0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(ax, ay, az, MODEL_MATRIX[3]);
	}

	if (billboard != 0) {
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}

	if (camera_offset != 0.0) {
		VERTEX += camera_offset * normalize((inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
	}
}

vec4 rainbow(float light_offset, float sin_frequency, float rtime_scale) {
	float t = dot(TIME, 8.0) + fract(float(pid));
	float phase = 2.0 * 3.14 * sin_frequency * (t * rtime_scale);
	return vec4(
		light_offset + sin(phase),
		light_offset + sin(phase + radians(120.0)),
		light_offset + sin(phase + radians(240.0)),
		1.0
	);
}

float get_fisheye(float prog) {
	switch (ease_fisheye) {
		case 1: return mix(fisheye.x, fisheye.y, prog);
		case 2: return get_eased_valuef_prog(generic_curve_A, fisheye.x, fisheye.y, prog);
		case 3: return get_eased_valuef_prog(generic_curve_B, fisheye.x, fisheye.y, prog);
		case 4: return get_eased_valuef_prog(generic_curve_C, fisheye.x, fisheye.y, prog);
		case 5: return get_eased_valuef_prog(generic_curve_D, fisheye.x, fisheye.y, prog);
		default: return fisheye.x;
	}
}

vec2 get_trail_options(float prog) {
	float tl = trail_length.x;
	float tw = trail_width.x;
	switch (ease_trail_length) {
		case 1: tl = mix(trail_length.x, trail_length.y, prog); break;
		case 2: tl = get_eased_valuef_prog(generic_curve_A, trail_length.x, trail_length.y, prog); break;
		case 3: tl = get_eased_valuef_prog(generic_curve_B, trail_length.x, trail_length.y, prog); break;
		case 4: tl = get_eased_valuef_prog(generic_curve_C, trail_length.x, trail_length.y, prog); break;
		case 5: tl = get_eased_valuef_prog(generic_curve_D, trail_length.x, trail_length.y, prog); break;
		default: break;
	}
	switch (ease_trail_width) {
		case 1: tw = mix(trail_width.x, trail_width.y, prog); break;
		case 2: tw = get_eased_valuef_prog(generic_curve_A, trail_width.x, trail_width.y, prog); break;
		case 3: tw = get_eased_valuef_prog(generic_curve_B, trail_width.x, trail_width.y, prog); break;
		case 4: tw = get_eased_valuef_prog(generic_curve_C, trail_width.x, trail_width.y, prog); break;
		case 5: tw = get_eased_valuef_prog(generic_curve_D, trail_width.x, trail_width.y, prog); break;
		default: break;
	}
	return vec2(1.0 - tl, clamp(tw, 0.0, 99.0));
}

float get_alpha_dissolve_driver(float prog) {
	switch (ease_alpha_dissolve) {
		case 1: return texture(generic_curve_A, vec2(prog, 0.0)).r;
		case 2: return texture(generic_curve_B, vec2(prog, 0.0)).r;
		case 3: return texture(generic_curve_C, vec2(prog, 0.0)).r;
		case 4: return texture(generic_curve_D, vec2(prog, 0.0)).r;
		default: return 1.0 - prog;
	}
}

float get_shift_gradient(float prog) {
	switch (ease_shift_gradient) {
		case 1: return mix(shift_gradient, final_shift_gradient, prog);
		case 2: return get_eased_valuef_prog(generic_curve_A, shift_gradient, final_shift_gradient, prog);
		case 3: return get_eased_valuef_prog(generic_curve_B, shift_gradient, final_shift_gradient, prog);
		case 4: return get_eased_valuef_prog(generic_curve_C, shift_gradient, final_shift_gradient, prog);
		case 5: return get_eased_valuef_prog(generic_curve_D, shift_gradient, final_shift_gradient, prog);
		default: return shift_gradient;
	}
}

float get_shading(float original, int profile) {
	float safe_orig = max(original, 0.0);
	switch (profile) {
		case 1: return safe_orig;
		case 2: return pow(safe_orig, 8.0);
		case 3: return pow(safe_orig, 32.0);
		case 4: return pow(safe_orig, 64.0);
		case 5: return pow(safe_orig, 256.0);
		default: return 1.0;
	}
}

vec2 get_animated_uv(vec2 uv, vec4 animate, float prog) {
	float driver = prog;
	switch (int(floor(abs(animate.w)))) {
		case 0: driver = 1.0; break;
		case 1: driver = TIME; break;
		case 2: driver = prog; break;
		case 3: driver = texture(generic_curve_A, vec2(prog, 0.0)).r; break;
		case 4: driver = texture(generic_curve_B, vec2(prog, 0.0)).r; break;
		case 5: driver = texture(generic_curve_C, vec2(prog, 0.0)).r; break;
		case 6: driver = texture(generic_curve_D, vec2(prog, 0.0)).r; break;
		default: break;
	}
	vec2 anim = animate.xy * driver;
	if (animate.z > 0.0) {
		anim = animate.xy * (floor(driver * animate.z) / animate.z);
	}
	return uv + anim;
}

float get_transformed_sampler(vec2 uv, sampler2D sample_tex, vec4 polarize, vec4 animate, float prog) {
	vec2 plruv = uv;
	if (polarize.w > 0.0) {
		plruv = polar_coordinates(uv, polarize.xy, polarize.z, polarize.w);
	}
	plruv = get_animated_uv(plruv, animate, prog);
	return texture(sample_tex, plruv).r;
}

float get_overlay(vec2 uv, float prog) {
	if (enable_overlay == 0) {
		return 0.0;
	}
	vec2 is = vec2(0.0);
	if (index_shift_overlay_texture == 1) {
		is = vec2(
			random(vec2(pseed + 1.13, -pseed - 2.71)),
			random(vec2(-pseed - 3.17, pseed + 4.39))
		);
	}

	float a = 0.0;
	float b = 0.0;
	float m = 0.0;
	if (enable_overlay <= 5) {
		a = pow(get_transformed_sampler(uv + is, overlay_a, polarize_overlay_a, animate_overlay_a, prog), sharpen_oabm.x) * mix_oabm.x;
	}
	if (enable_overlay <= 4 || enable_overlay == 6) {
		b = pow(get_transformed_sampler(uv - is, overlay_b, polarize_overlay_b, animate_overlay_b, prog), sharpen_oabm.y) * mix_oabm.y;
	}
	if (enable_overlay == 1 || enable_overlay == 2 || enable_overlay == 7) {
		m = pow(get_transformed_sampler(uv, overlay_mask, polarize_overlay_mask, vec4(0.0), prog), sharpen_oabm.z) * mix_oabm.z;
	}

	switch (enable_overlay) {
		case 1: return (a * b * m) * overlay_str;
		case 2: return (mix(a, b, mix_oabm.w) * m) * overlay_str;
		case 3: return (a * b) * overlay_str;
		case 4: return mix(a, b, mix_oabm.w) * overlay_str;
		case 5: return a * overlay_str;
		case 6: return b * overlay_str;
		case 7: return m * overlay_str;
		default: return 0.0;
	}
}

float get_distortion(vec2 uv, float prog) {
	if (enable_texture_distortion == 0) {
		return 0.0;
	}
	vec2 is = vec2(0.0);
	if (index_shift_distort_texture == 1) {
		is = vec2(
			random(vec2(pseed + 1.13, -pseed - 2.71)),
			random(vec2(-pseed - 3.17, pseed + 4.39))
		);
	}

	float a = 0.0;
	float b = 0.0;
	float m = 0.0;
	if (enable_texture_distortion <= 5) {
		a = pow(get_transformed_sampler(uv - is, txdistort_a, polarize_txdist_a, animate_txdist_a, prog), sharpen_dabm.x) * mix_dabm.x;
	}
	if (enable_texture_distortion <= 4 || enable_texture_distortion == 6) {
		b = pow(get_transformed_sampler(uv + is, txdistort_b, polarize_txdist_b, animate_txdist_b, prog), sharpen_dabm.y) * mix_dabm.y;
	}
	if (enable_texture_distortion == 1 || enable_texture_distortion == 2 || enable_texture_distortion == 7) {
		m = pow(get_transformed_sampler(uv, txdistort_mask, polarize_txdist_mask, vec4(0.0), prog), sharpen_dabm.z) * mix_dabm.z;
	}

	switch (enable_texture_distortion) {
		case 1: return a * b * m;
		case 2: return mix(a, b, mix_dabm.w) * m;
		case 3: return a * b;
		case 4: return mix(a, b, mix_dabm.w);
		case 5: return a;
		case 6: return b;
		case 7: return m;
		default: return 0.0;
	}
}

float create_image(vec2 uv, float prog) {
	float image = 1.0;

	vec2 norm_dir = (length(emission_dir) > 0.00001) ? normalize(emission_dir) : vec2(0.0, 1.0);
	vec2 eased_dir = get_emission_dir_prog(prog, norm_dir);
	vec2 accel = get_eased_valuev2_prog(acceleration_curve, acceleration.xy, acceleration.zw, prog);

	float size_mult = (particle_size * 0.5) * texture(size_curve, vec2(prog, 0.0)).r;
	float feather_mult = particle_feather * texture(feather_curve, vec2(prog, 0.0)).r;
	float size_min = min(randomize_size.x, randomize_size.y);
	float size_max = max(randomize_size.x, randomize_size.y);
	float feather_min = min(randomize_feather.x, randomize_feather.y);
	float feather_max = max(randomize_feather.x, randomize_feather.y);

	float spread_rad = radians(emission_spread);
	float half_pi = radians(90.0);
	vec2 twl_base = (use_trail == 1) ? get_trail_options(prog) : vec2(0.0);

	for (int i = 0; i < particles; i++) {
		float fi = float(i);
		float r2 = random(vec2(fi));
		float r = (r2 - 0.5) * 2.0;

		float ip_rand = random(vec2(fi, 0.0));
		float ip = maintain_ip_domain ? (ip_rand * initial_particle_position) : ((ip_rand - 0.5) * 2.0 * initial_particle_position);
		float iv = random(vec2(0.0, fi)) * initial_particle_velocity;

		vec2 init_vel = eased_dir * iv;
		vec2 init_pos = norm_dir * ip;
		vec2 vel = init_vel + (accel * prog);
		vec2 pos = init_pos + (vel * prog);

		vec2 puv = rotate(uv, vec2(0.5), (spread_rad * r) + half_pi);

		float df = 1.0;
		if (factor_distance > 0.0) {
			df = (1.0 - safe_smoothstep(distance_edges.x, distance_edges.y, length(pos))) / factor_distance;
		}

		float ps = size_mult * mix(size_min, size_max, r2) * df;
		float pf = feather_mult * mix(feather_min, feather_max, r2) * df;

		float circ = circle(puv + pos, ps, pf);
		float line = 1.0;
		if (use_trail == 1) {
			vec2 twl = trail_factor_distance ? (twl_base * df) : twl_base;
			line = sdSegment(puv, 1.0 - pos, 1.0 - pos * twl.x, pf * twl.y);
		}

		image *= clamp(circ * line, 0.0, 1.0);
	}
	return image;
}

float process_image(float image, float ovly) {
	float original_image = 1.0 - image;
	float col = get_shading(original_image, shading);
	if (chunky_color > 0) {
		col = floor(col * float(chunky_color)) / float(chunky_color);
	}
	return col;
}

float blob_image(float image) {
	if (blob_step > 0.0) {
		return step(image, blob_step);
	}
	return 1.0 - image;
}

void fragment() {
	if (front_cull && FRONT_FACING) { discard; }
	if (back_cull && !FRONT_FACING) { discard; }

	float prog = get_progress();

	// Transformed UV
	vec2 moduv = rotate(scale_uv(UV, 1.0 / uv_scale.x, 1.0 / uv_scale.y), vec2(0.5), radians(uv_rot) + radians(90.0));
	vec2 uv = spherize(moduv, fisheye_origin, get_fisheye(prog), vec2(0.0)) + particle_origin;
	float d = get_distortion(UV, prog);
	if (enable_texture_distortion != 0) {
		uv -= vec2(txdistort_str) / distortion_fix;
		uv += txdistort_str * d;
	}

	float ovly = get_overlay(uv, prog);

	// Procedural Metaball Splash
	float image = create_image(uv, prog);
	float col = process_image(image, ovly);
	float original_image = 1.0 - image;

	// Chromatic Aberration (heavy)
	if (apply_chroma != 0 && chroma_samples != 0) {
		vec4 chroma_sum = vec4(0.0);
		vec4 weight_sum = vec4(0.0);
		vec2 chroma_uv = uv;
		float step_inc = 1.0 / float(chroma_samples);
		for (float i = 0.0; i <= 1.0; i += step_inc) {
			vec2 ca_uv = chroma_uv;
			switch (apply_chroma) {
				case 1: ca_uv = chroma_uv + (i - 0.5) * chroma_offset; break;
				case 2: ca_uv = mix(chroma_uv, vec2(0.5), (i - 0.5) * chroma_offset); break;
				case 3: ca_uv = chroma_uv + vec2(chroma_uv.y - 0.5, 0.5 - chroma_uv.x) * (i - 0.5) * chroma_offset; break;
				default: break;
			}
			vec4 ca_color = vec4(process_image(create_image(ca_uv, prog), ovly));
			vec4 ca_weight = vec4(
				i,
				1.0 - abs(i * 2.0 - 1.0),
				1.0 - i,
				0.5
			);
			chroma_sum += ca_color * ca_color * ca_weight;
			weight_sum += ca_weight;
		}
		vec4 chroma_split = sqrt(chroma_sum / max(weight_sum, vec4(0.00001)));
		col = grayscale(chroma_split.rgb, 0);
		ALBEDO.rgb = chroma_split.rgb;
		ALPHA = chroma_split.a;
	}

	// Gradient Mapping
	vec4 _color = texture(color_gradient, vec2(col + get_shift_gradient(prog), 0.0));

	// Iridescence
	if (apply_iridescence == 0) {
		ALBEDO *= _color.rgb;
	} else {
		vec2 _rainpc = polar_coordinates(
			UV - 0.5 * 2.0,
			vec2(0.5),
			iridescence_size,
			iridescence.w - (cos(TIME * 0.2 * iridescence_time_scale) + 1.0)
		) + vec2(0.0, sin(TIME * 0.2 * iridescence_time_scale) + 1.0);
		vec4 _rainbowcol = rainbow(iridescence.x, abs(length(_rainpc) * 0.001), 1.0);
		float _rcut = 1.0;
		switch (apply_iridescence) {
			case 1:
				_rcut = 1.0 - step(blob_step + iridescence.y, 1.0 - col);
				ALBEDO *= mix(_rainbowcol.rgb, _color.rgb, _rcut);
				break;
			case 2:
				_rcut = 1.0 - safe_smoothstep(iridescence.y, blob_step + iridescence.z, 1.0 - col);
				ALBEDO *= mix(_rainbowcol.rgb, _color.rgb, _rcut);
				break;
			case 3:
				_rcut = step(blob_step + iridescence.y, 1.0 - col);
				ALBEDO *= mix(grayscale(_rainbowcol.rgb, 0) + _color.rgb, _color.rgb, 1.0 - _rcut);
				break;
			case 4:
				_rcut = 1.0 - safe_smoothstep(iridescence.y, blob_step + iridescence.z, 1.0 - col);
				ALBEDO *= mix(grayscale(_rainbowcol.rgb, 0) + _color.rgb, _color.rgb, _rcut);
				break;
			default:
				ALBEDO *= _color.rgb;
				break;
		}
	}
	ALBEDO *= emission_intensity;

	// Alpha & Dissolve
	float image_alpha = blob_image(image);
	float _dissolver = original_image;
	switch (alpha_dissolve) {
		case 1:
			image_alpha = 1.0 - step(_dissolver, remap(get_alpha_dissolve_driver(prog), vec2(0.0, 1.0), alpha_edge.yx));
			break;
		case 2:
			image_alpha = safe_smoothstep(remap(get_alpha_dissolve_driver(prog), vec2(0.0, 1.0), alpha_edge.yx), 1.0, _dissolver);
			break;
		default:
			break;
	}
	image_alpha += mix(0.0, ovly, image_alpha);
	ALPHA *= clamp(image_alpha, 0.0, 1.0) * COLOR.a;
	if (shading != 0) {
		ALPHA *= _color.a;
	}

	// Proximity Fade (Godot 4.3+ / 4.8 Forward+ reverse-Z & D3D12-safe)
	if (proximity_fade_distance > 0.0) {
		float depth_tex = textureLod(depth_texture, SCREEN_UV, 0.0).r;
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_tex, 1.0);
		view_pos.xyz /= view_pos.w;
		float faux_offset = (1.0 - get_shading(original_image, pf_offset_calculation)) * proximity_fade_offset;
		float depth_diff = (VERTEX.z - faux_offset) - view_pos.z;
		ALPHA *= clamp(smoothstep(0.0, proximity_fade_distance, depth_diff), 0.0, 1.0);
	}
}
