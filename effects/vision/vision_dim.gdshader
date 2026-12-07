// World-XZ fog-of-war compositor for the player vision cone.
//
// Samples the visibility mask by reconstructed world XZ, projected onto the
// mask axes: mask_uv = (dot(world.xz - mask_center, axis_u|v)) / mask_world_size
// + 0.5. VisionMask derives the axes from the mask camera basis, so this shader
// holds no orientation of its own; the defaults are the authored top-down basis.
// Materials reading hint_screen_texture are transparent-queue in 3D, so this
// draws after the opaque screen copy: transparent VFX are not captured.
// shortcut: transparent VFX stay undimmed, revisit if VFX reveal unseen areas.
//
// The dim quad's material must keep render_priority = RENDER_PRIORITY_MIN
// (-128), authored in vision_mask.tscn, so this pass draws first in the
// transparent queue: transparent-queue neighbours (occluded outline hulls and
// VFX) then draw after it and stay bright on top instead of being erased.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D mask_texture : hint_default_black, repeat_disable, filter_linear;
uniform vec2 mask_center = vec2(0.0);
uniform vec2 mask_axis_u = vec2(1.0, 0.0);
uniform vec2 mask_axis_v = vec2(0.0, 1.0);
uniform float mask_world_size = 32.0;
uniform float dim_strength : hint_range(0.0, 1.0) = 0.75;
uniform float desaturation : hint_range(0.0, 1.0) = 0.6;
uniform float min_visible_radius = 2.5;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 world_position = world.xyz / world.w;

	// Reversed-Z: depth 0.0 is the far plane / sky. Treat sky as unseen so
	// far-plane reconstruction artifacts cannot leak a false visibility value.
	float visible = 0.0;
	if (depth > 0.0) {
		vec2 rel = world_position.xz - mask_center;
		vec2 mask_uv = vec2(dot(rel, mask_axis_u), dot(rel, mask_axis_v)) / mask_world_size + vec2(0.5);
		if (all(greaterThanEqual(mask_uv, vec2(0.0))) && all(lessThanEqual(mask_uv, vec2(1.0)))) {
			visible = smoothstep(0.2, 0.8, textureLod(mask_texture, mask_uv, 0.0).r);
		}
		// Soft disc around the observer: the cone apex leaves the player's own
		// outside-sector pixels unseen. Kept inside the depth > 0 branch, since a
		// far-plane point would reconstruct to a huge |rel| anyway and the disc
		// must never brighten the sky.
		float disc = 1.0 - smoothstep(min_visible_radius * 0.6, min_visible_radius, length(rel));
		visible = max(visible, disc);
	}

	vec3 scene = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	vec3 grey = vec3(dot(scene, vec3(0.299, 0.587, 0.114)));
	vec3 unseen = mix(scene, grey, desaturation) * (1.0 - dim_strength);
	ALBEDO = mix(unseen, scene, visible);
}
