shader_type canvas_item;

// Keeps art pixels crisp and evenly sized while a panel zooms by fractions of a pixel.
// Needs linear filtering: only the seam between two art pixels is blended.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 at = UV * size;
	vec2 seam = floor(at + 0.5);
	vec2 span = max(fwidth(at), vec2(0.0001));
	at = seam + clamp((at - seam) / span, -0.5, 0.5);
	COLOR = texture(TEXTURE, at / size) * tint;
}
