shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Stylized forest floor: grass meadow with a pale dirt trail winding through it.
// Trail curve matches Trail.center_x() / Trail.half_width() in GDScript.

uniform vec3 grass_dark : source_color = vec3(0.106, 0.271, 0.098);
uniform vec3 grass_mid : source_color = vec3(0.220, 0.427, 0.137);
uniform vec3 grass_light : source_color = vec3(0.388, 0.580, 0.200);
uniform vec3 grass_dry : source_color = vec3(0.549, 0.573, 0.251);
uniform vec3 dirt_dark : source_color = vec3(0.447, 0.329, 0.204);
uniform vec3 dirt_mid : source_color = vec3(0.686, 0.557, 0.396);
uniform vec3 dirt_light : source_color = vec3(0.812, 0.729, 0.565);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

float trail_center(float z) {
	return 3.4 * sin(z * 0.072) + 1.5 * sin(z * 0.185 + 1.2);
}

float trail_half_width(float z) {
	return 2.15 + 0.45 * sin(z * 0.21);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w = world_pos.xz;
	float d = abs(w.x - trail_center(w.y));
	float hw = trail_half_width(w.y);

	float edge = (fbm(w * 0.42) - 0.5) * 2.4;
	float path = 1.0 - smoothstep(hw - 0.9, hw + 1.5, d + edge);

	// Grass: layered patches from three tones plus dry straw in the sun.
	float patch = fbm(w * 0.16);
	float blades = vnoise(w * 7.0) * 0.5 + vnoise(w * 17.0) * 0.5;
	vec3 grass = mix(grass_dark, grass_mid, smoothstep(0.2, 0.75, patch));
	grass = mix(grass, grass_light, smoothstep(0.45, 0.95, patch) * 0.85);
	grass = mix(grass, grass_dry, smoothstep(0.62, 0.98, fbm(w * 0.09 + 11.0)) * 0.32);
	grass *= 0.88 + 0.24 * blades;

	// Trail: packed earth with lighter dust and small stones.
	float grit = fbm(w * 3.3 + 5.0);
	vec3 dirt = mix(dirt_dark, dirt_mid, smoothstep(0.25, 0.8, grit));
	dirt = mix(dirt, dirt_light, smoothstep(0.55, 0.95, fbm(w * 0.55 - 3.0)) * 0.7);
	dirt *= 0.9 + 0.2 * vnoise(w * 22.0);

	// Slightly darker, mossy seam where the grass spills onto the path.
	float seam = smoothstep(hw - 1.6, hw + 0.2, d) * (1.0 - smoothstep(hw + 0.2, hw + 2.2, d));
	vec3 seam_col = mix(grass_dark, dirt_dark, 0.45) * 0.85;

	vec3 col = mix(grass, dirt, path);
	col = mix(col, seam_col, seam * 0.45);

	ALBEDO = col;
	ROUGHNESS = 0.97;
	SPECULAR = 0.12;
}
