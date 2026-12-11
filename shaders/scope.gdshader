shader_type canvas_item;
// Full-screen rifle scope: black outside a circle, thin reticle inside,
// a soft dark edge and slight lens tint.

uniform float radius = 0.46;
uniform vec4 reticle_color : source_color = vec4(0.02, 0.02, 0.02, 1.0);

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (FRAGCOORD.xy - size * 0.5) / size.y; // height-normalised
	float r = length(p);
	float edge = smoothstep(radius, radius - 0.03, r);
	float px = 1.0 / size.y;
	// Crosshair lines, thicker toward the edge (duplex reticle).
	float thick = mix(px * 1.2, px * 5.0, step(0.12, max(abs(p.x), abs(p.y))));
	float line = max(step(abs(p.x), thick) , step(abs(p.y), thick));
	float dot_ = step(r, px * 2.5);
	float ret = max(line, dot_) * step(r, radius);
	vec3 lens = vec3(0.0);
	float alpha = 1.0 - edge;
	alpha = max(alpha, ret);
	// Slight vignette just inside the edge.
	alpha = max(alpha, smoothstep(radius - 0.12, radius, r) * 0.35);
	COLOR = vec4(mix(lens, reticle_color.rgb, ret), alpha);
}
