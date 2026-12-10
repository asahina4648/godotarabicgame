extends Node3D

## "Langkah di Hutan" — builds the forest valley from the Stylized Nature MegaKit,
## drops the traveller on the trail and hands control to the player + camera rig.

const ASSET := "res://assets/nature/%s.gltf"
const TERRAIN_X0 := -56.0
const TERRAIN_X1 := 56.0
const TERRAIN_Z0 := -92.0
const TERRAIN_Z1 := 30.0
const TERRAIN_STEP := 1.4

var player: CharacterBody3D
var cam_rig: Node3D
var hud: CanvasLayer
var state: RefCounted

var _env: Environment
var _sun: DirectionalLight3D
var _level_root: Node3D
var _relics: Array = []
var _guardians: Array = []
var _gate: Node3D
var _near_relic: Node3D
var _active_guardian: Node3D
var _forest: Node3D
var _props: Node3D
var _mm_root: Node3D
var _rng := RandomNumberGenerator.new()
var _lowfx := false
var _quality := 1.0

func _ready() -> void:
	_rng.seed = 20261129
	for a in OS.get_cmdline_user_args():
		if a == "--lowfx":
			_lowfx = true
		if a == "--selftest":
			_run_selftest()
			return
	if OS.has_feature("web"):
		var q: String = str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('q') || ''", true))
		if q == "low":
			_quality = 0.45
		elif q == "min":
			_quality = 0.08
	_setup_environment()
	_setup_sun()
	_build_terrain()
	_forest = Node3D.new()
	_forest.name = "Forest"
	add_child(_forest)
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	_mm_root = Node3D.new()
	_mm_root.name = "Scatter"
	add_child(_mm_root)
	_build_landmarks()
	_build_backdrop()
	_scatter_ground_cover()
	_spawn_player()
	_setup_camera()
	_setup_hud()
	_boot_game()
	_handle_cli()

# ---------------------------------------------------------------- environment

func _setup_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 6.0

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.80, 0.90, 0.95)
	env.fog_light_energy = 0.85
	env.fog_density = 0.010
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.2
	env.fog_depth_begin = 22.0
	env.fog_depth_end = 160.0

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.18

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env

func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.945, 0.84)
	sun.light_energy = 1.85
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.rotation_degrees = Vector3(-52, 141, 0)
	sun.name = "Sun"
	add_child(sun)
	_sun = sun
	if OS.has_feature("web"):
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 48.0
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		if _quality < 1.0:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 34.0
		if _quality < 0.15:
			sun.shadow_enabled = false
	if _lowfx:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 42.0

	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.light_color = Color(0.62, 0.78, 0.95)
	fill.light_energy = 0.15
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-22, -48, 0)
	add_child(fill)

# ------------------------------------------------------------------- terrain

func _build_terrain() -> void:
	var mesh := _terrain_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrain.gdshader")

	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.material_override = mat

	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape()
	tri.backface_collision = true
	shape.shape = tri
	body.add_child(shape)

	var root := Node3D.new()
	root.name = "Terrain"
	root.add_child(mi)
	root.add_child(body)
	add_child(root)

func _terrain_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int((TERRAIN_X1 - TERRAIN_X0) / TERRAIN_STEP)
	var nz := int((TERRAIN_Z1 - TERRAIN_Z0) / TERRAIN_STEP)
	var e := 0.6
	for ix in nx:
		for iz in nz:
			var x0 := TERRAIN_X0 + ix * TERRAIN_STEP
			var x1 := x0 + TERRAIN_STEP
			var z0 := TERRAIN_Z0 + iz * TERRAIN_STEP
			var z1 := z0 + TERRAIN_STEP
			var p00 := Vector3(x0, Trail.height(x0, z0), z0)
			var p10 := Vector3(x1, Trail.height(x1, z0), z0)
			var p01 := Vector3(x0, Trail.height(x0, z1), z1)
			var p11 := Vector3(x1, Trail.height(x1, z1), z1)
			_tri(st, p00, p10, p01, e)
			_tri(st, p10, p11, p01, e)
	return st.commit()

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, e: float) -> void:
	var n := _normal(a.x, a.z, e)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(_normal(b.x, b.z, e))
	st.add_vertex(b)
	st.set_normal(_normal(c.x, c.z, e))
	st.add_vertex(c)

func _normal(x: float, z: float, e: float) -> Vector3:
	var dx := Trail.height(x - e, z) - Trail.height(x + e, z)
	var dz := Trail.height(x, z - e) - Trail.height(x, z + e)
	return Vector3(dx, 2.0 * e, dz).normalized()

# ------------------------------------------------------------------- helpers

func _scene_mesh(name: String) -> Dictionary:
	var inst: Node3D = load(ASSET % name).instantiate()
	var mi := _find_mesh_instance(inst)
	var xf := _relative_transform(inst, mi)
	var mesh: Mesh = mi.mesh
	var surf_mat: Material = null
	if mesh.get_surface_count() > 0:
		surf_mat = mesh.surface_get_material(0)
	var albedo_tex: Texture2D = null
	var albedo_col := Color(1, 1, 1, 1)
	if surf_mat is StandardMaterial3D:
		albedo_tex = (surf_mat as StandardMaterial3D).albedo_texture
		albedo_col = (surf_mat as StandardMaterial3D).albedo_color
	inst.free()
	return {"mesh": mesh, "xf": xf, "tex": albedo_tex, "color": albedo_col}

func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found:
			return found
	return null

func _relative_transform(root: Node, node: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _wind_material(tex: Texture2D, color: Color, strength: float, sway: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/foliage_wind.gdshader")
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("wind_strength", strength)
	mat.set_shader_parameter("sway_height", sway)
	return mat

# ------------------------------------------------------------------ scenery

func _spawn(name: String, x: float, z: float, s: float, rot_y: float, tint := Color(1, 1, 1), collide := false, dy := 0.0) -> Node3D:
	var node: Node3D = load(ASSET % name).instantiate()
	node.position = Vector3(x, Trail.height(x, z) + dy, z)
	node.rotation_degrees.y = rot_y
	node.scale = Vector3(s, s, s)
	_forest.add_child(node)
	if tint != Color(1, 1, 1):
		_tint_foliage(node, tint)
	if collide:
		_add_trunk_collider(node, x, z, s)
	return node

func _tint_foliage(node: Node, tint: Color) -> void:
	for mi in _all_mesh_instances(node):
		for i in mi.mesh.get_surface_count():
			var base: Material = mi.mesh.surface_get_material(i)
			if base is StandardMaterial3D:
				var sm := base as StandardMaterial3D
				var mat := sm.duplicate() as StandardMaterial3D
				mat.vertex_color_use_as_albedo = false
				mat.albedo_color = tint
				mi.set_surface_override_material(i, mat)

func _all_mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_all_mesh_instances(child))
	return out

func _add_trunk_collider(node: Node3D, x: float, z: float, s: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5 * s
	cyl.height = 5.0 * s
	shape.shape = cyl
	shape.position = Vector3(0, 2.4 * s, 0)
	body.add_child(shape)
	node.add_child(body)

func _build_landmarks() -> void:
	# Hero composition mirrors the reference frame: heavy trunk on the left with
	# its canopy overhead, pines and a twisted tree on the right, an orange tree
	# mid-distance and boulders under it.
	var hero := [
		{"n": "CommonTree_5", "x": -2.2, "z": 7.4, "s": 1.85, "r": 18, "col": true},
		{"n": "CommonTree_1", "x": -7.0, "z": 1.6, "s": 1.30, "r": -58, "col": true},
		{"n": "Pine_2", "x": 6.6, "z": 6.2, "s": 1.25, "r": 12, "col": true},
		{"n": "Pine_4", "x": 10.6, "z": -3.2, "s": 1.10, "r": 128, "col": true},
		{"n": "Pine_5", "x": 8.2, "z": -9.6, "s": 1.15, "r": -40, "col": true},
		{"n": "Pine_1", "x": -8.4, "z": -9.4, "s": 1.45, "r": 70, "col": true},
		{"n": "CommonTree_2", "x": 4.2, "z": -15.5, "s": 1.55, "r": 24, "tint": Color(1.0, 0.62, 0.26), "col": true},
		{"n": "Pine_4", "x": 11.8, "z": -14.5, "s": 1.20, "r": 34, "col": true},
		{"n": "CommonTree_3", "x": -3.6, "z": -30.0, "s": 1.25, "r": -10},
		{"n": "CommonTree_4", "x": 10.5, "z": -27.0, "s": 1.15, "r": 140},
		{"n": "Pine_2", "x": 16.5, "z": -18.0, "s": 1.10, "r": 80},
		{"n": "Pine_3", "x": -12.4, "z": -20.0, "s": 1.20, "r": 100},
		{"n": "CommonTree_4", "x": -9.4, "z": 12.5, "s": 1.10, "r": -120},
		{"n": "Pine_3", "x": 9.8, "z": 15.5, "s": 1.10, "r": 210},
	]
	for h in hero:
		_spawn(h.n, h.x, h.z, h.s, h.r, h.get("tint", Color(1, 1, 1)), h.get("col", false))

	# Boulders and the rocks lining the trail.
	var rocks := [
		{"n": "Rock_Medium_1", "x": -3.4, "z": 5.4, "s": 0.95, "r": 132},
		{"n": "Rock_Medium_2", "x": 3.4, "z": -17.2, "s": 1.20, "r": 24},
		{"n": "Rock_Medium_3", "x": 6.6, "z": -5.6, "s": 0.85, "r": 78},
		{"n": "Rock_Medium_1", "x": -4.6, "z": -3.2, "s": 0.70, "r": 12},
		{"n": "Rock_Medium_2", "x": 9.2, "z": -23.0, "s": 1.00, "r": 156},
		{"n": "Rock_Medium_3", "x": -8.2, "z": -14.0, "s": 0.90, "r": 64},
		{"n": "Rock_Medium_1", "x": 4.4, "z": 11.6, "s": 0.52, "r": 42},
		{"n": "Rock_Medium_2", "x": -5.8, "z": 10.4, "s": 0.72, "r": 88},
	]
	for r in rocks:
		var node := _spawn(r.n, r.x, r.z, r.s, r.r)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.5 * r.s, 1.1 * r.s, 1.5 * r.s)
		shape.shape = box
		shape.position = Vector3(0, 0.35 * r.s, 0)
		body.add_child(shape)
		node.add_child(body)

	# Bracket mushrooms climbing the hero trunk, like the reference frame.
	_spawn("Mushroom_Laetiporus", -1.25, 7.55, 0.55, -78, Color(1, 1, 1), false, 2.1)
	_spawn("Mushroom_Laetiporus", -1.15, 7.15, 0.42, -84, Color(1, 1, 1), false, 2.9)
	_spawn("Mushroom_Laetiporus", -1.38, 7.9, 0.34, -70, Color(1, 1, 1), false, 1.45)
	_spawn("Mushroom_Laetiporus", -7.1, 1.9, 0.30, 30, Color(1, 1, 1), false, 1.6)

	# Flower and mushroom pockets close to the camera.
	var pockets := [
		{"n": "Flower_3_Group", "x": -1.5, "z": 4.2, "s": 0.32},
		{"n": "Flower_3_Group", "x": 5.8, "z": -4.0, "s": 0.30},
		{"n": "Mushroom_Common", "x": 3.0, "z": 12.6, "s": 0.95},
		{"n": "Mushroom_Common", "x": 3.5, "z": 13.1, "s": 0.65},
		{"n": "Mushroom_Common", "x": -5.0, "z": 9.8, "s": 0.75},
		{"n": "Bush_Common_Flowers", "x": -3.6, "z": 8.6, "s": 0.72},
		{"n": "Bush_Common_Flowers", "x": 5.4, "z": -1.2, "s": 0.80},
	]
	for p in pockets:
		_spawn(p.n, p.x, p.z, p.s, _rng.randf_range(0, 360))

func _build_backdrop() -> void:
	# Pines on the valley walls so the trail is enclosed but the sky stays open.
	var placed := 0
	var tries := 0
	var names := ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5", "CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"]
	while placed < 150 and tries < 1000:
		tries += 1
		var z := _rng.randf_range(-82.0, 26.0)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var lateral := _rng.randf_range(9.0, 46.0)
		var x := Trail.center_x(z) + side * lateral
		if Trail.distance_to_path(x, z) < 9.0:
			continue
		if absf(x) > 50.0:
			continue
		var n: String = names[_rng.randi() % names.size()]
		_spawn(n, x, z, _rng.randf_range(0.9, 1.5), _rng.randf_range(0, 360))
		placed += 1

func _scatter_ground_cover() -> void:
	# Grass, ferns, plants and pebbles as multi-meshes (one draw call per type).
	_scatter("Grass_Common_Short", 16000, 0.05, 16.0, 0.22, 0.34, 0.18)
	_scatter("Grass_Common_Tall", 520, 0.40, 13.0, 0.26, 0.40, 0.22)
	_scatter("Fern_1", 260, 0.70, 13.0, 0.16, 0.30, 0.06)
	_scatter("Fern_1", 80, 1.60, 20.0, 0.22, 0.36, 0.06)
	_scatter("Plant_1", 400, 0.20, 15.0, 0.25, 0.45, 0.10)
	_scatter("Plant_1_Big", 65, 1.10, 10.0, 0.20, 0.32, 0.05)
	_scatter("Bush_Common_Flowers", 45, 1.10, 12.0, 0.40, 0.65, 0.05)
	_scatter_on_path("Pebble_Round_1", 25, 0.0)
	_scatter_on_path("Pebble_Square_2", 22, 0.0)
	_scatter_on_path("Pebble_Round_3", 20, 0.0)
	_place_path_stones()

func _scatter(name: String, count: int, near: float, far: float, smin: float, smax: float, sway: float) -> void:
	var info := _scene_mesh(name)
	var xforms: Array[Transform3D] = []
	for i in int(count * _quality):
		var z := _rng.randf_range(-70.0, 26.0)
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var lateral := Trail.half_width(z) + near + pow(_rng.randf(), 1.15) * (far - near)
		var x := Trail.center_x(z) + side * lateral + _rng.randf_range(-0.7, 0.7)
		if absf(x) > 50.0:
			continue
		var s := _rng.randf_range(smin, smax)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU))
		basis = basis.rotated(basis.x, _rng.randf_range(-0.08, 0.08))
		basis = basis.rotated(basis.z, _rng.randf_range(-0.08, 0.08))
		basis = basis.scaled(Vector3(s, s * _rng.randf_range(0.9, 1.15), s))
		xforms.append(Transform3D(basis, Vector3(x, Trail.height(x, z) - 0.02, z)))
	_commit_multimesh(name, info, xforms, sway, false)

func _scatter_on_path(name: String, count: int, sink: float) -> void:
	var info := _scene_mesh(name)
	var xforms: Array[Transform3D] = []
	for i in int(count * _quality):
		var z := _rng.randf_range(-48.0, 20.0)
		var x := Trail.center_x(z) + _rng.randf_range(-1.7, 1.7)
		var s := _rng.randf_range(0.55, 1.0)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		xforms.append(Transform3D(basis, Vector3(x, Trail.height(x, z) - sink, z)))
	_commit_multimesh(name, info, xforms, 0.0, false)

func _place_path_stones() -> void:
	var names := ["RockPath_Round_Small_1", "RockPath_Round_Small_2", "RockPath_Square_Small_1", "RockPath_Square_Small_3", "RockPath_Round_Thin"]
	var zs: Array[float] = []
	var z := 16.0
	while z > -46.0:
		zs.append(z)
		z -= _rng.randf_range(2.6, 5.0)
	for n in names:
		var info := _scene_mesh(n)
		var xforms: Array[Transform3D] = []
		for zz in zs:
			if _rng.randf() > 0.24:
				continue
			var lz: float = zz + _rng.randf_range(-1.2, 1.2)
			var x: float = Trail.center_x(lz) + _rng.randf_range(-1.4, 1.4)
			var s := _rng.randf_range(0.32, 0.62)
			var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
			xforms.append(Transform3D(basis, Vector3(x, Trail.height(x, lz) + 0.01, lz)))
		_commit_multimesh(n, info, xforms, 0.0, false)

func _commit_multimesh(name: String, info: Dictionary, xforms: Array[Transform3D], sway: float, shadows: bool) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = info["mesh"]
	mm.instance_count = xforms.size()
	var base_xf: Transform3D = info["xf"]
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i] * base_xf)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if info["tex"] != null:
		var strength := 0.0
		if sway > 0.0:
			strength = 0.09 if name.begins_with("Grass") else 0.05
		var tint: Color = info["color"]
		if name.begins_with("Grass"):
			tint = tint * Color(0.84, 0.97, 0.80)
		mmi.material_override = _wind_material(info["tex"], tint, strength, 1.4)
	_mm_root.add_child(mmi)

# -------------------------------------------------------------------- player

func _spawn_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Traveller"
	player.set_script(load("res://scripts/player.gd"))
	var start_z := 10.0
	var start_x := Trail.center_x(start_z)
	player.position = Vector3(start_x, Trail.height(start_x, start_z) + 0.2, start_z)
	add_child(player)

func _setup_camera() -> void:
	cam_rig = Node3D.new()
	cam_rig.name = "CameraRig"
	cam_rig.set_script(load("res://scripts/camera_rig.gd"))
	add_child(cam_rig)
	cam_rig.set("target", player)

func _setup_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/hud.gd"))
	add_child(hud)

# ----------------------------------------------------------------- game loop

const SPAWN_Z := 10.0
const GATE_Z := -42.0

var _cli_test := false


func _boot_game() -> void:
	if state != null:
		return
	state = load("res://scripts/game_state.gd").new()
	if not state.call("load_bank"):
		push_error("bank kosong")
		return
	hud.set("player", player)
	hud.call("bind", state)
	state.level_started.connect(_on_level_started)
	state.answered.connect(_on_answered)
	hud.answer_requested.connect(_on_answer_requested)
	hud.continue_requested.connect(_on_continue_pressed)
	hud.retry_requested.connect(_on_retry_pressed)
	hud.interact_requested.connect(_on_interact)
	state.call("begin")


func _on_level_started(index: int, level: Dictionary) -> void:
	_build_level(index, level)
	_apply_mood(index, level)
	var x := Trail.center_x(SPAWN_Z)
	player.global_position = Vector3(x, Trail.height(x, SPAWN_Z) + 0.2, SPAWN_Z)
	player.velocity = Vector3.ZERO
	player.set("input_locked", false)
	player.set_touch_move(Vector2.ZERO)
	_near_relic = null
	_active_guardian = null
	hud.set_interact_available(false, "")


func _build_level(index: int, level: Dictionary) -> void:
	_clear_level_nodes()
	_level_root = Node3D.new()
	_level_root.name = "LevelNodes"
	add_child(_level_root)

	var words: Array = level.get("words", [])
	for i in words.size():
		var z := 2.0 - i * 5.4
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := Trail.center_x(z) + side * 1.6
		var relic := Node3D.new()
		relic.name = "Word%d" % i
		relic.set_script(load("res://scripts/relic.gd"))
		relic.call("setup", i, Vector3(x, Trail.height(x, z) + 0.1, z))
		relic.picked.connect(_on_relic_picked)
		_level_root.add_child(relic)
		_relics.append(relic)

	var guards := int(level.get("guardians", 3))
	var gspeed := float(level.get("guardian_speed", 1.5))
	for g in guards:
		var z := -3.0 - g * 7.4
		var x := Trail.center_x(z)
		var guard := Node3D.new()
		guard.name = "Guardian%d" % g
		guard.set_script(load("res://scripts/guardian.gd"))
		guard.call("setup", g, Vector3(x, Trail.height(x, z) + 0.05, z), gspeed, player)
		guard.engaged.connect(_on_guardian_engaged)
		_level_root.add_child(guard)
		_guardians.append(guard)

	_gate = Node3D.new()
	_gate.name = "Gate"
	_gate.set_script(load("res://scripts/gate.gd"))
	var gx := Trail.center_x(GATE_Z)
	_gate.call("setup", Vector3(gx, Trail.height(gx, GATE_Z), GATE_Z))
	_level_root.add_child(_gate)


func _clear_level_nodes() -> void:
	if is_instance_valid(_level_root):
		_level_root.queue_free()
	_level_root = null
	_relics.clear()
	_guardians.clear()
	_gate = null


func _apply_mood(index: int, level: Dictionary) -> void:
	var t := 0.0 if state.levels.size() < 2 else float(index) / float(state.levels.size() - 1)
	if _env:
		_env.fog_density = float(level.get("fog", 0.01))
		_env.fog_light_color = Color(0.80, 0.90, 0.95).lerp(Color(0.29, 0.37, 0.47), t * 0.6)
	if _sun:
		_sun.light_energy = 1.85 - 0.8 * t
		_sun.light_color = Color(1.0, 0.945, 0.84).lerp(Color(1.0, 0.79, 0.6), t * 0.75)


func _process(_delta: float) -> void:
	if state == null or player == null:
		return
	if _cli_test:
		return
	if int(state.get("phase")) != 0:
		hud.set_interact_available(false, "")
		return

	var nearest: Node3D = null
	var best := 3.2
	for relic in _relics:
		if not is_instance_valid(relic) or bool(relic.get("taken")):
			continue
		var d := player.global_position.distance_to(relic.global_position)
		if d < best:
			best = d
			nearest = relic
	_near_relic = nearest

	if nearest != null:
		hud.set_interact_available(true, "Ambil kata · tekan E")
		return

	if is_instance_valid(_gate) and not bool(_gate.get("open")):
		var gd := player.global_position.distance_to(_gate.global_position)
		if gd < 7.5:
			if bool(state.call("gate_ready")):
				_gate.call("lift")
				player.set("input_locked", true)
				state.call("clear_gate")
			else:
				hud.set_interact_available(false, "Gerbang terkunci · " + str(state.call("gate_missing")))
			return

	hud.set_interact_available(false, "Cari kata bercahaya di jalur")


func _on_relic_picked(index: int) -> void:
	if state:
		state.call("take_word", index)


func _on_guardian_engaged(guard: Node3D) -> void:
	if _cli_test or _active_guardian != null or state == null:
		return
	if int(state.get("phase")) != 0:
		return
	_active_guardian = guard
	guard.call("hold")
	player.set("input_locked", true)
	player.set_touch_move(Vector2.ZERO)
	state.call("ask")


func _on_answer_requested(index: int) -> void:
	if state and int(state.get("phase")) == 1:
		state.call("answer", index)


func _on_answered(correct: bool, _chosen: int, _question: Dictionary) -> void:
	var guard := _active_guardian
	_active_guardian = null
	if is_instance_valid(guard):
		if correct:
			guard.call("dissolve")
		else:
			guard.call("flash_danger", true)
			guard.call("release")
			var away: Vector3 = player.global_position - guard.global_position
			away.y = 0.0
			if away.length() < 0.01:
				away = Vector3(0, 0, 1)
			player.velocity += away.normalized() * 7.0
			var t := get_tree().create_timer(0.8)
			t.timeout.connect(func() -> void:
				if is_instance_valid(guard):
					guard.call("flash_danger", false))
	player.set("input_locked", int(state.get("phase")) != 0)


func _on_interact() -> void:
	if _near_relic and is_instance_valid(_near_relic) and not bool(_near_relic.get("taken")):
		_near_relic.call("pick")


func _on_continue_pressed() -> void:
	if state:
		state.call("advance")


func _on_retry_pressed() -> void:
	if state:
		state.call("retry")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_E and state and int(state.get("phase")) == 0:
			_on_interact()
			get_viewport().set_input_as_handled()


# -------------------------------------------------------------------- selftest

func _run_selftest() -> void:
	var s = load("res://scripts/game_state.gd").new()
	var fails: Array = []
	if not s.call("load_bank"):
		print("SELFTEST FAIL bank")
		get_tree().quit(1)
		return
	s.call("begin")
	print("SELFTEST level=1 words=%d guardians=%d lives=%d" % [s.call("word_total"), s.call("guardians_required"), s.lives])
	for i in int(s.call("word_total")):
		if not s.call("take_word", i):
			fails.append("take_word %d" % i)
	if bool(s.call("gate_ready")):
		fails.append("gate opened with 0 kaidah")
	for k in int(s.call("guardians_required")):
		var q: Dictionary = s.call("ask")
		if q.is_empty():
			fails.append("ask returned empty")
			break
		if not s.call("answer", int(q["answer"])):
			fails.append("correct answer rejected")
	if not bool(s.call("gate_ready")):
		fails.append("gate still locked after kaidah")
	if not bool(s.call("clear_gate")):
		fails.append("clear_gate failed")
	if not bool(s.call("advance")):
		fails.append("advance failed")
	print("SELFTEST level=2 index=%d lives=%d score=%d" % [s.level_index, s.lives, s.score])
	while int(s.lives) > 0:
		var q: Dictionary = s.call("ask")
		if q.is_empty():
			fails.append("ask empty while draining lives")
			break
		s.call("answer", (int(q["answer"]) + 1) % 4)
	if int(s.get("phase")) != 3:
		fails.append("lost phase not reached")
	print("SELFTEST lost lives=%d phase=%d" % [s.lives, s.get("phase")])
	s.call("retry")
	if int(s.lives) != 3 or int(s.call("word_total")) < 1:
		fails.append("retry did not reset")
	print("SELFTEST retry lives=%d words=%d" % [s.lives, s.call("word_total")])
	s.level_index = s.levels.size() - 1
	s.call("retry")
	for i in int(s.call("word_total")):
		s.call("take_word", i)
	for k in int(s.call("guardians_required")):
		var q: Dictionary = s.call("ask")
		if q.is_empty():
			break
		s.call("answer", int(q["answer"]))
	s.call("clear_gate")
	s.call("advance")
	if int(s.get("phase")) != 4:
		fails.append("victory phase not reached")
	print("SELFTEST won phase=%d score=%d words=%d" % [s.get("phase"), s.score, s.collection.size()])
	if fails.is_empty():
		print("SELFTEST OK")
		get_tree().quit(0)
	else:
		print("SELFTEST FAIL ", fails)
		get_tree().quit(1)


# ----------------------------------------------------------------------- cli

func _handle_cli() -> void:
	var shot := ""
	var nohud := false
	var walk := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a == "--nohud":
			nohud = true
		elif a == "--walktest":
			walk = true
	if nohud and hud:
		hud.visible = false
	_cli_test = walk or shot != ""
	if walk:
		_walk_test()
	elif shot != "":
		_capture(shot)

func _walk_test() -> void:
	var start := player.global_position
	player.set_touch_move(Vector2(0, -1))
	await get_tree().create_timer(1.5).timeout
	var moved := player.global_position.distance_to(start)
	player.set_touch_move(Vector2.ZERO)
	player.request_jump()
	await get_tree().create_timer(0.3).timeout
	print("WALK_TEST moved=%.2f airborne=%s" % [moved, not player.is_on_floor()])
	get_tree().quit()

func _capture(path: String) -> void:
	if _lowfx:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	for i in (8 if _lowfx else 45):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT_SAVED ", path, " ", img.get_size(), " err=", err)
	get_tree().quit()
