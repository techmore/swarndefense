shader_type canvas_item;

// A light old-monitor pass: colour fringing at the edges, scanlines, vignette.
uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 off = SCREEN_UV - 0.5;
	float edge = dot(off, off);
	vec2 shift = off * edge * 0.003;
	vec3 col = vec3(
		texture(screen, SCREEN_UV + shift).r,
		texture(screen, SCREEN_UV).g,
		texture(screen, SCREEN_UV - shift).b);
	col *= 0.94 + 0.06 * sin(SCREEN_UV.y / SCREEN_PIXEL_SIZE.y * 2.094);
	col *= 1.0 - edge * 0.7;
	COLOR = vec4(col, 1.0);
}
