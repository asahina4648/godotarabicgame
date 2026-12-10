class_name Trail
extends RefCounted

## Shared terrain model: the dirt trail winds through a shallow forest valley.
## The exact same curve is evaluated in shaders/terrain.gdshader.

static var _noise: FastNoiseLite

static func noise() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 1337
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.04
		_noise.fractal_octaves = 3
		_noise.fractal_gain = 0.45
	return _noise

static func center_x(z: float) -> float:
	return 3.4 * sin(z * 0.072) + 1.5 * sin(z * 0.185 + 1.2)

static func half_width(z: float) -> float:
	return 2.15 + 0.45 * sin(z * 0.21)

static func distance_to_path(x: float, z: float) -> float:
	return absf(x - center_x(z))

static func height(x: float, z: float) -> float:
	var d := distance_to_path(x, z)
	var rolling := noise().get_noise_2d(x, z) * 1.1 + sin(x * 0.14) * cos(z * 0.11) * 0.25
	var side_lift := smoothstep(0.0, 1.0, clampf((d - 6.0) / 22.0, 0.0, 1.0)) * 1.5
	var flat := smoothstep(half_width(z) * 0.8, half_width(z) + 5.0, d)
	return rolling * (0.10 + 0.90 * flat) + side_lift

static func point(z: float, lateral: float) -> Vector3:
	var x := center_x(z) + lateral
	return Vector3(x, height(x, z), z)
