shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// A glowing dot that never shrinks below a couple of pixels, so the swarm still
// reads as a cloud from across the system.
uniform vec3 tint = vec3(1.0, 0.04, 0.07);
uniform float bulk = 1.0;
varying float seed;

void vertex() {
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec4 center = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	float size = max(0.09, -center.z * 0.0021) * (0.7 + seed * 0.7) * bulk;
	POSITION = PROJECTION_MATRIX * (center + vec4(VERTEX.xy * size * 2.0, 0.0, 0.0));
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float core = smoothstep(0.7, 0.35, d);
	vec3 color = tint + seed * 0.06;
	float pulse = 0.8 + 0.2 * sin(TIME * 5.0 + seed * 40.0);
	// Big ones get a hard shell around the core.
	float shell = step(1.5, bulk) * smoothstep(0.12, 0.0, abs(d - 0.8));
	core = max(core * mix(1.0, 0.75, step(1.5, bulk)), shell);
	ALBEDO = color * core * pulse * 1.6;
	ALPHA = core;
}
