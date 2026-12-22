class_name WorldAtlas
extends RefCounted
## Pure sampling. Each worker owns a separate instance and its own packed arrays.

const RELIEF: FastNoiseLite = preload("res://scripts/atlas/Relief.tres")
const SIZE := 210.0
const LIMIT := 23
const ORIGIN := Vector2(-105, -200)
const SEED := 347017
const REGIONS := ["Overgrowth", "Rustlands", "Drowned City", "Silent Peaks", "Origin"]

var key: Vector2i
var steps: int
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var trees: Array[Transform3D] = []
var task: int = -1


static func cell(p: Vector3) -> Vector2i:
	return Vector2i(((Vector2(p.x, p.z) - ORIGIN) / SIZE).floor())


static func valid(k: Vector2i) -> bool:
	return maxi(absi(k.x), absi(k.y)) <= LIMIT


static func region(p: Vector2) -> int:
	if p.distance_to(Vector2(3650, -3710)) < 1140:
		return 4
	if p.y < -2100 + 320 * sin(p.x * 0.0012):
		return 3
	if p.y > 2350 + 400 * sin(p.x * 0.001):
		return 2
	if p.x > 1730 + 260 * cos(p.y * 0.002):
		return 1
	return 0


static func elevation(p: Vector2, seed_value: int = SEED) -> float:
	var phase: float = (seed_value % 997) * 0.01
	var north: float = smoothstep(1400, 4200, -p.y)
	var delta: float = smoothstep(1900, 3550, p.y)
	var river: float = 580 * sin(p.y * 0.00091 + phase) + 85 * sin(p.y * 0.004)
	var slopes: float = smoothstep(40, 960, absf(p.x - river))
	var hills: float = RELIEF.get_noise_2d(p.x * 2 + phase, p.y * 2) * 23 + RELIEF.get_noise_2d(p.x * 9, p.y * 9) * 3
	var ridge: float = (1.0 - absf(RELIEF.get_noise_2d(p.x * 0.5, p.y * 0.5))) * 275 * north
	var crater: float = p.distance_to(Vector2(3650, -3710))
	var rim: float = 165 * exp(-pow((crater - 1010) / 340, 2))
	var base: float = 5 - p.y * 0.014 + slopes * (35 + hills + ridge + 140 * north) + rim
	var wild: float = lerpf(base, -24 + hills, delta)
	return lerpf(6 + hills * 0.75, wild, smoothstep(220, 1050, p.length()))


static func sample(p: Vector2) -> float:
	# Every resolution uses the same piecewise linear edge profile.
	var grid: Vector2 = (p - ORIGIN) / SIZE
	if fposmod(p.x - ORIGIN.x, SIZE) == 0 or fposmod(p.y - ORIGIN.y, SIZE) == 0:
		var q: Vector2 = grid * 16
		var a: Vector2 = ORIGIN + q.floor() * (SIZE / 16)
		var b: Vector2 = ORIGIN + q.ceil() * (SIZE / 16)
		return lerpf(elevation(a), elevation(b), (q - q.floor()).length())
	return elevation(p)


static func overview() -> Image:
	var map: Image = Image.create(235, 235, false, Image.FORMAT_RGB8)
	var palette: Array[Color] = [Color("588563"), Color("ad6c48"), Color("3b7887"), Color("a4acbc"), Color("bb995a")]
	for y: int in 235:
		for x: int in 235:
			var p: Vector2 = ORIGIN + (Vector2(x, y) + Vector2.ONE * 0.5) * 42 - Vector2.ONE * SIZE * LIMIT
			var light: float = clampf(0.88 + (elevation(p) - elevation(p - Vector2(42, 42))) * 0.012, 0.48, 1.24)
			map.set_pixel(x, y, palette[region(p)] * light)
	return map


func build() -> void:
	var start: Vector2 = ORIGIN + Vector2(key) * SIZE
	var step: float = SIZE / steps
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + key.x * 997 + key.y
	for z: int in steps + 1:
		for x: int in steps + 1:
			var p: Vector2 = start + Vector2(x, z) * step
			var h: float = sample(p)
			vertices.append(Vector3(p.x, h, p.y))
			var normal := Vector3(elevation(p - Vector2.RIGHT) - elevation(p + Vector2.RIGHT), 2, elevation(p - Vector2.DOWN) - elevation(p + Vector2.DOWN)).normalized()
			normals.append(normal)
			colors.append(Color(0, clampf(0.42 + h * 0.003, 0.15, 0.87), float(h < 0), 1))
			if x < steps and z < steps:
				var i: int = z * (steps + 1) + x
				indices.append_array(PackedInt32Array([i, i+1, i+steps+2, i, i+steps+2, i+steps+1]))
			if steps == 32 and x > 0 and z > 0 and normal.y > 0.88 and region(p) == 0 and h > 0 and rng.randf() < 0.28 + RELIEF.get_noise_2d(p.x * 7, p.y * 7) * 0.27:
				p += Vector2(rng.randf_range(-2, 0), rng.randf_range(-2, 0))
				h = elevation(p)
				var basis := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.72, 1.32))
				trees.append(Transform3D(basis, Vector3(p.x, h - 0.23, p.y)))

