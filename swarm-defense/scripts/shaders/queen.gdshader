shader_type spatial;

// Dark chitin split by glowing veins. The glow follows her health and temper.
uniform float rage = 0.0;
uniform float hurt = 0.0;
uniform float shell = 0.0;
varying vec3 local;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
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

void vertex() {
	local = VERTEX;
	VERTEX += NORMAL * sin(TIME * (2.0 + rage * 3.0) + VERTEX.z * 2.0) * 0.05;
}

void fragment() {
	float n = noise(local * 2.6) * 0.65 + noise(local * 6.0 + 4.0) * 0.35;
	float vein = smoothstep(0.075, 0.0, abs(n - 0.5));
	float beat = 0.55 + 0.45 * sin(TIME * (2.5 + rage * 5.0) - local.z * 1.5);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 glow = mix(vec3(1.0, 0.08, 0.12), vec3(1.0, 0.4, 0.05), rage);
	ALBEDO = mix(vec3(0.16, 0.05, 0.09), vec3(0.34, 0.12, 0.2), n);
	ROUGHNESS = 0.35;
	EMISSION = glow * vein * beat * (1.3 + rage) + glow * rim * 0.4 + vec3(1.0, 0.7, 0.6) * hurt * 0.5;
	EMISSION = mix(EMISSION, vec3(0.6, 0.3, 1.0) * (rim * 2.0 + vein * 0.5 + 0.08), shell);
}
