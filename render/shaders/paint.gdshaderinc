// The original palette and lighting equations target display RGB. Godot Forward+
// composites in linear light. Geometry carries the original 32-bit normal as well
// as the signed emission mask, independent of Godot's compressed normal channel.
vec3 display_light(vec3 rgb) {
    vec3 c = max(rgb, vec3(0.0));
    return mix(c / 12.92, pow((c + 0.055) / 1.055,vec3(2.4)), step(vec3(0.04045),c));
}

// The original battlefield blends dust, mist and emissive ribbons in display
// space. Preserve those values until the grade, which cancels the viewport's
// automatic transfer. Editor previews and the title keep the normal pipeline.
global uniform bool board_buffer;

vec3 board_light(vec3 rgb) {
    return board_buffer ? max(rgb, vec3(0.0)) : display_light(rgb);
}

vec3 sample_display(vec3 rgb) {
    return board_buffer ? display_light(rgb) : rgb;
}
