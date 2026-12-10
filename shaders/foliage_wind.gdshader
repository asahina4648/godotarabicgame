shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_disabled;

// Alpha-masked foliage (grass, ferns, flowers, bushes) with a gentle wind sway.
// The kit stores leaf colour in vertex colours, so COLOR is part of the albedo.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float wind_strength = 0.10;
uniform float wind_speed = 1.35;
uniform float sway_height = 1.4;
uniform float alpha_scissor = 0.35;
uniform float flatten = 0.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float phase = world.x * 0.42 + world.z * 0.31;
	float sway = sin(TIME * wind_speed + phase) * 0.7 + sin(TIME * wind_speed * 2.31 + phase * 1.7) * 0.3;
	VERTEX.x += sway * wind_strength * h * h;
	VERTEX.z += sway * wind_strength * 0.55 * h * h;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float a = c.a * tint.a;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ALBEDO = c.rgb * COLOR.rgb * tint.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.0;
	BACKLIGHT = vec3(0.30, 0.42, 0.12) * 0.7;
}
