shader_type canvas_item;
render_mode unshaded;

// Apply displacement after Control layout so the icon moves at subpixel
// resolution every rendered frame while its pointer target stays in place.
instance uniform float amplitude = 5.0;

void vertex() {
	VERTEX.y += sin(TIME * 4.2) * amplitude;
}
