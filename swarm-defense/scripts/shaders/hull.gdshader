shader_type spatial;

// Plated hull: panel seams, uneven plates and a scatter of lit windows.
uniform vec3 tint : source_color = vec3(0.8, 0.76, 0.7);
uniform vec3 window : source_color = vec3(1.0, 0.68, 0.3);
uniform float plates = 7.0;
uniform float lit = 0.1;

varying vec3 local;
varying vec3 facing;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

void vertex() {
	local = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 a = abs(facing);
	vec2 uv = a.x > a.y && a.x > a.z ? local.zy : (a.y > a.z ? local.xz : local.xy);
	vec2 g = uv * plates + 0.37;
	// Seams and windows fade out before they get small enough to shimmer.
	float detail = clamp(1.4 - max(fwidth(g.x), fwidth(g.y)) * 4.0, 0.0, 1.0);
	float plate = hash(floor(g));
	vec2 f = fract(g);
	float seam = max(step(f.x, 0.07), step(f.y, 0.07)) * detail;
	vec2 w = g * vec2(3.0, 2.0);
	vec2 wf = fract(w);
	float on = step(1.0 - lit, hash(floor(w) + 7.0)) * step(a.y, 0.6);
	on *= step(0.25, wf.x) * step(wf.x, 0.75) * step(0.3, wf.y) * step(wf.y, 0.7) * detail;
	ALBEDO = tint * mix(1.0, 0.72 + plate * 0.45, detail) * (1.0 - seam * 0.55);
	ROUGHNESS = 0.4 + plate * 0.35;
	METALLIC = 0.15;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = tint * 0.035 + vec3(0.25, 0.45, 0.7) * rim * 0.16 + window * on * 1.7;
}
