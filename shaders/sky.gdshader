shader_type sky;

// Bright storybook sky: pale blue zenith, warm haze at the horizon, soft cumulus.

uniform vec3 zenith : source_color = vec3(0.227, 0.549, 0.835);
uniform vec3 horizon : source_color = vec3(0.831, 0.925, 0.973);
uniform vec3 haze : source_color = vec3(1.0, 0.957, 0.878);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.996, 0.984);
uniform vec3 cloud_shade : source_color = vec3(0.702, 0.784, 0.863);
uniform float cloud_cover = 0.44;
uniform float cloud_scale = 1.55;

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
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p *= 2.07;
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 col = mix(horizon, zenith, pow(up, 0.55));
	col = mix(col, haze, pow(1.0 - up, 12.0) * 0.55);

	if (LIGHT0_ENABLED) {
		float sun = max(dot(dir, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * pow(sun, 6.0) * 0.20;
		col += LIGHT0_COLOR * pow(sun, 900.0) * 3.0;
	}

	if (dir.y > 0.01) {
		vec2 uv = dir.xz / (dir.y + 0.18) * cloud_scale;
		float base = fbm(uv * 0.9);
		float detail = fbm(uv * 2.4);
		float mass = base * 0.72 + detail * 0.28;
		float cover = smoothstep(cloud_cover, cloud_cover + 0.24, mass);
		float shade = smoothstep(cloud_cover + 0.03, cloud_cover + 0.30, detail);
		vec3 cloud = mix(cloud_shade, cloud_light, shade);
		float fade = smoothstep(0.01, 0.22, dir.y);
		col = mix(col, cloud, cover * fade * 0.95);
	}

	COLOR = col;
}
