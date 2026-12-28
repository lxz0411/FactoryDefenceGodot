// Left, north, right, south in world XZ. The interior has positive depth.
uniform vec4 board_rect = vec4(-18.5, -18.5, 18.5, 18.5);

vec2 board_distance(vec2 p) {
	return min(p - board_rect.xy, board_rect.zw - p);
}

float board_edge(vec2 p) {
	vec2 q = board_distance(p);
	return min(q.x, q.y);
}
