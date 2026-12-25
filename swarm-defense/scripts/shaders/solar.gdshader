shader_type spatial;

// Solar blanket: dark cells, copper lines, and a sheen that moves with the view.
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec2 g = local.xz * vec2(16.0, 10.0);
	float detail = clamp(1.5 - max(fwidth(g.x), fwidth(g.y)) * 3.0, 0.0, 1.0);
	vec2 f = fract(g);
	float line = max(step(f.x, 0.1), step(f.y, 0.07)) * detail;
	float sheen = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 cell = mix(vec3(0.02, 0.05, 0.2), vec3(0.12, 0.3, 0.75), sheen);
	ALBEDO = mix(cell, vec3(0.75, 0.5, 0.25), line * 0.6);
	METALLIC = 0.3;
	ROUGHNESS = 0.25;
	EMISSION = cell * 0.35;
}
