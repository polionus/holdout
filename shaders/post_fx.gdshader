shader_type canvas_item;
// Full-screen film look: subtle chromatic aberration, vignette and grain.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.4;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.035;
uniform float aberration : hint_range(0.0, 0.01) = 0.0012;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	vec3 c;
	c.r = texture(screen_tex, uv + d * aberration).r;
	c.g = texture(screen_tex, uv).g;
	c.b = texture(screen_tex, uv - d * aberration).b;
	float v = smoothstep(0.95, 0.25, length(d * vec2(1.0, 0.8)) * 1.4);
	c *= mix(1.0 - vignette_strength, 1.0, v);
	float n = hash(uv * 1000.0 + fract(TIME * 7.13)) - 0.5;
	c += n * grain_strength * (1.0 - dot(c, vec3(0.333)) * 0.5);
	COLOR = vec4(c, 1.0);
}
