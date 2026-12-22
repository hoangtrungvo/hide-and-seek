shader_type canvas_item;

// Lop loc bang VHS: nhieu, soc ngang, lech mau, vignette, nhip tim.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float danger = 0.0;
uniform float pulse = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.1, 0.05);

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float line = floor(uv.y * 180.0);
	float jitter = (rnd(vec2(line, floor(TIME * 14.0))) - 0.5) * (0.0012 + danger * 0.006);
	float band = smoothstep(0.03, 0.0, abs(fract(uv.y - TIME * 0.11) - 0.5));
	uv.x += jitter + band * 0.004;
	float split = 0.0016 + danger * 0.004 + pulse * 0.003;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(split, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(split, 0.0)).b;
	col = floor(col * 28.0 + rnd(uv + fract(TIME))) / 28.0;
	col += (rnd(uv * 3.0 + fract(TIME * 7.0)) - 0.5) * 0.07;
	col *= 0.93 + 0.07 * step(0.5, fract(FRAGCOORD.y * 0.5));
	float d = distance(SCREEN_UV, vec2(0.5));
	float vig = smoothstep(0.85, 0.3, d);
	col *= mix(0.45, 1.0, vig);
	col = mix(col, vec3(0.45, 0.0, 0.0), clamp((danger * 0.5 + pulse * danger) * (1.0 - vig), 0.0, 0.85));
	col = mix(col, flash_color, flash);
	COLOR = vec4(col, 1.0);
}
