// One grid covers both the buildable battlefield and the empty ground
// around it. The survey pass draws ten samples per world tile.
uniform sampler2D survey : filter_linear, repeat_disable;
vec2 survey_uv(vec2 world) {
    return vec2(.5) + world * (10. / vec2(textureSize(survey, 0)));
}
float survey_sight(vec2 world) {
    return textureLod(survey, survey_uv(world), 0.).r;
}
