shader_type spatial;
render_mode unshaded;

// Chunky, quantized planet lit from sun_dir, with a thin atmosphere at the rim.
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
uniform float seed = 0.0;
uniform vec3 sea : source_color = vec3(0.03, 0.09, 0.28);
uniform vec3 land : source_color = vec3(0.30, 0.42, 0.12);
uniform vec3 high : source_color = vec3(0.72, 0.62, 0.36);
uniform vec3 air : source_color = vec3(0.25, 0.55, 1.0);

varying vec3 local;
varying vec3 world_normal;

float hash(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.11, 0.17, 0.13) + seed * 0.0137);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}
float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + 7.1;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local = normalize(VERTEX);
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 p = floor(normalize(local) * 90.0) / 90.0;
	float h = fbm(p * 2.6 + seed);
	vec3 col = mix(sea * 0.7, sea * 1.4, smoothstep(0.25, 0.48, h));
	if (h > 0.49) { col = mix(land, high, smoothstep(0.52, 0.66, h)); }
	if (abs(p.y) + h * 0.25 > 1.0) { col = vec3(0.85, 0.92, 1.0); }
	float clouds = fbm(p * vec3(3.0, 5.5, 3.0) + vec3(TIME * 0.006, 0.0, seed));
	col = mix(col, vec3(0.9), smoothstep(0.56, 0.66, clouds) * 0.75);

	vec3 n = normalize(world_normal);
	float light = dot(n, sun_dir);
	float day = floor(smoothstep(-0.12, 0.7, light) * 7.0) / 7.0;
	float cities = step(0.49, h) * step(0.8, hash(floor(p * 45.0))) * smoothstep(0.02, -0.2, light);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col * (0.012 + day * 1.05) + vec3(1.0, 0.6, 0.2) * cities * 0.5 + air * rim * (0.08 + 1.3 * smoothstep(-0.25, 0.5, light));
}
