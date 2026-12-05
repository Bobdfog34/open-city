extends Node3D

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const CAR_SCENE := preload("res://scenes/car.tscn")
const NPC_SCENE := preload("res://scenes/npc.tscn")

const GRID := 5
const BLOCK := 40.0
const ROAD := 16.0
const CAR_COUNT := 8
const NPC_COUNT := 14
const GROUND_SIZE := 400.0

const PALETTE := [
	Color(0.82, 0.78, 0.72),
	Color(0.6, 0.68, 0.75),
	Color(0.72, 0.6, 0.52),
	Color(0.55, 0.62, 0.68),
	Color(0.78, 0.7, 0.62),
	Color(0.5, 0.55, 0.62),
	Color(0.7, 0.72, 0.68),
	Color(0.65, 0.58, 0.55),
]

var rng := RandomNumberGenerator.new()
var _window_tex: ImageTexture
var _window_tex_lit: ImageTexture


func _ready() -> void:
	rng.seed = 20261205
	_window_tex = _make_window_texture(false)
	_window_tex_lit = _make_window_texture(true)
	_setup_environment()
	_build_ground()
	_build_city()
	_spawn_player()
	_spawn_cars()
	_spawn_npcs()


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.2, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.82, 0.92)
	sky_mat.ground_bottom_color = Color(0.15, 0.15, 0.17)
	sky_mat.ground_horizon_color = Color(0.6, 0.65, 0.7)
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.65, 0.75, 0.88)
	env.fog_density = 0.0035
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	_build_clouds()


func _make_window_texture(lit: bool) -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1))
	for y in range(4, 64, 14):
		for x in range(4, 64, 12):
			var c: Color
			if lit and rng.randf() > 0.45:
				c = Color(1.0, 0.92, 0.6)
			else:
				c = Color(0.12, 0.16, 0.22)
			img.fill_rect(Rect2(x, y, 8, 9), c)
	return ImageTexture.create_from_image(img)


func _build_clouds() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 0.9)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 10:
		var mi := MeshInstance3D.new()
		var m := SphereMesh.new()
		m.radius = rng.randf_range(8.0, 18.0)
		m.height = m.radius * 0.45
		m.radial_segments = 8
		m.rings = 4
		m.material = mat
		mi.mesh = m
		mi.position = Vector3(
			rng.randf_range(-220.0, 220.0),
			rng.randf_range(55.0, 80.0),
			rng.randf_range(-220.0, 220.0)
		)
		add_child(mi)


func _build_ground() -> void:
	_add_static_box(
		Vector3(0, -0.5, 0),
		Vector3(GROUND_SIZE, 1.0, GROUND_SIZE),
		Color(0.35, 0.48, 0.28)
	)
	_add_visual_box(
		Vector3(0, 0.01, 0),
		Vector3(320, 0.02, 320),
		Color(0.24, 0.24, 0.26)
	)


func _build_city() -> void:
	var cell := BLOCK + ROAD
	var half := GRID * cell * 0.5
	var road_coords: Array[float] = []
	for i in GRID - 1:
		road_coords.append(-half + cell * (i + 1) - ROAD * 0.5)
	for gx in GRID:
		for gz in GRID:
			var cx: float = -half + cell * 0.5 + gx * cell
			var cz: float = -half + cell * 0.5 + gz * cell
			_add_visual_box(
				Vector3(cx, 0.08, cz),
				Vector3(BLOCK, 0.16, BLOCK),
				Color(0.58, 0.58, 0.6)
			)
			var count := rng.randi_range(1, 3)
			for i in count:
				var w := rng.randf_range(9.0, 17.0)
				var d := rng.randf_range(9.0, 17.0)
				var h := rng.randf_range(8.0, 36.0)
				var margin := 2.5
				var ex: float = maxf(BLOCK * 0.5 - margin - w * 0.5, 0.0)
				var ez: float = maxf(BLOCK * 0.5 - margin - d * 0.5, 0.0)
				var ox := rng.randf_range(-ex, ex)
				var oz := rng.randf_range(-ez, ez)
				var col: Color = PALETTE[rng.randi() % PALETTE.size()]
				col = col.darkened(rng.randf_range(0.0, 0.2))
				_add_building(Vector3(cx + ox, 0.16, cz + oz), Vector3(w, h, d), col)
			_place_block_props(cx, cz)
	_build_road_dashes(road_coords, cell, half)
	_build_crosswalks(road_coords, half)
	_build_street_lamps(road_coords, cell, half)


func _add_building(base: Vector3, size: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	var use_lit := rng.randf() > 0.5
	mat.albedo_texture = _window_tex_lit if use_lit else _window_tex
	var face := maxf(size.x, size.z)
	mat.uv1_scale = Vector3(face / 3.5, size.y / 3.5, 1.0)
	bm.material = mat
	mesh.mesh = bm
	mesh.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(mesh)
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(size.x + 0.5, 0.4, size.z + 0.5)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col.darkened(0.4)
	rm.material = rmat
	roof.mesh = rm
	roof.position = Vector3(0, size.y + 0.2, 0)
	body.add_child(roof)
	if size.y > 20.0:
		var ant := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.05
		am.bottom_radius = 0.12
		am.height = 3.0
		am.radial_segments = 6
		var amat := StandardMaterial3D.new()
		amat.albedo_color = Color(0.3, 0.3, 0.32)
		am.material = amat
		ant.mesh = am
		ant.position = Vector3(size.x * 0.2, size.y + 1.9, size.z * 0.15)
		body.add_child(ant)
	body.position = base
	add_child(body)


func _place_block_props(cx: float, cz: float) -> void:
	var edge := BLOCK * 0.5 - 1.5
	for i in 4:
		var along := rng.randf_range(-BLOCK * 0.35, BLOCK * 0.35)
		var pos: Vector3
		match i:
			0:
				pos = Vector3(cx + along, 0, cz - edge)
			1:
				pos = Vector3(cx + along, 0, cz + edge)
			2:
				pos = Vector3(cx - edge, 0, cz + along)
			3:
				pos = Vector3(cx + edge, 0, cz + along)
		if rng.randf() > 0.45:
			_add_tree(pos)
		elif rng.randf() > 0.5:
			_add_bush(pos)


func _add_tree(pos: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.14
	tm.bottom_radius = 0.2
	tm.height = 1.6
	tm.radial_segments = 6
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.4, 0.28, 0.18)
	tm.material = tmat
	trunk.mesh = tm
	trunk.position = pos + Vector3(0, 0.8, 0)
	add_child(trunk)
	var foliage := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.05
	fm.bottom_radius = rng.randf_range(1.2, 1.7)
	fm.height = rng.randf_range(2.4, 3.6)
	fm.radial_segments = 7
	fm.rings = 2
	var greens := [
		Color(0.2, 0.48, 0.22),
		Color(0.25, 0.55, 0.25),
		Color(0.18, 0.42, 0.2),
	]
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = greens[rng.randi() % greens.size()]
	fm.material = fmat
	foliage.mesh = fm
	foliage.position = pos + Vector3(0, 1.6 + fm.height * 0.35, 0)
	add_child(foliage)


func _add_bush(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = rng.randf_range(0.4, 0.7)
	m.height = m.radius * 1.4
	m.radial_segments = 7
	m.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.5, 0.24)
	m.material = mat
	mi.mesh = m
	mi.position = pos + Vector3(0, m.radius * 0.7, 0)
	add_child(mi)


func _build_street_lamps(road_coords: Array[float], cell: float, half: float) -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.25, 0.27, 0.3)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1, 0.95, 0.75)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1, 0.9, 0.6)
	bulb_mat.emission_energy_multiplier = 2.5
	for x in road_coords:
		for z_coord in road_coords:
			for corner in [
				Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)
			]:
				if rng.randf() > 0.7:
					continue
				var px: float = x + corner.x * (ROAD * 0.5 + 1.2)
				var pz: float = z_coord + corner.y * (ROAD * 0.5 + 1.2)
				if absf(px) > half or absf(pz) > half:
					continue
				_add_lamp(Vector3(px, 0, pz), pole_mat, bulb_mat)


func _add_lamp(pos: Vector3, pole_mat: Material, bulb_mat: Material) -> void:
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.1
	pm.height = 4.6
	pm.radial_segments = 6
	pm.material = pole_mat
	pole.mesh = pm
	pole.position = pos + Vector3(0, 2.3, 0)
	add_child(pole)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(1.2, 0.1, 0.1)
	am.material = pole_mat
	arm.mesh = am
	arm.position = pos + Vector3(0.55, 4.55, 0)
	add_child(arm)
	var bulb := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.18
	bm.height = 0.36
	bm.radial_segments = 8
	bm.rings = 4
	bm.material = bulb_mat
	bulb.mesh = bm
	bulb.position = pos + Vector3(1.1, 4.4, 0)
	add_child(bulb)


func _build_crosswalks(road_coords: Array[float], half: float) -> void:
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.92, 0.92, 0.94)
	for rx in road_coords:
		for rz in road_coords:
			for side in 4:
				var base: Vector3
				var along_z := false
				match side:
					0:
						base = Vector3(rx, 0.04, rz - ROAD * 0.5 - 1.5)
						along_z = true
					1:
						base = Vector3(rx, 0.04, rz + ROAD * 0.5 + 1.5)
						along_z = true
					2:
						base = Vector3(rx - ROAD * 0.5 - 1.5, 0.04, rz)
						along_z = false
					3:
						base = Vector3(rx + ROAD * 0.5 + 1.5, 0.04, rz)
						along_z = false
				if absf(base.x) > half + 6 or absf(base.z) > half + 6:
					continue
				for s in 6:
					var stripe := MeshInstance3D.new()
					var m := BoxMesh.new()
					if along_z:
						m.size = Vector3(0.55, 0.04, 3.2)
						stripe.position = base + Vector3((s - 2.5) * 2.4, 0, 0)
					else:
						m.size = Vector3(3.2, 0.04, 0.55)
						stripe.position = base + Vector3(0, 0, (s - 2.5) * 2.4)
					m.material = stripe_mat
					stripe.mesh = m
					add_child(stripe)


func _build_road_dashes(road_coords: Array[float], cell: float, half: float) -> void:
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.85, 0.8, 0.4)
	for coord in road_coords:
		var i := -half
		while i < half:
			var dash1 := MeshInstance3D.new()
			var m1 := BoxMesh.new()
			m1.size = Vector3(0.3, 0.05, 4.0)
			m1.material = dash_mat
			dash1.mesh = m1
			dash1.position = Vector3(coord, 0.03, i)
			add_child(dash1)
			var dash2 := MeshInstance3D.new()
			var m2 := BoxMesh.new()
			m2.size = Vector3(4.0, 0.05, 0.3)
			m2.material = dash_mat
			dash2.mesh = m2
			dash2.position = Vector3(i, 0.03, coord)
			add_child(dash2)
			i += 8.0


func _spawn_player() -> void:
	var player := PLAYER_SCENE.instantiate()
	player.position = Vector3(28.0, 2.0, 28.0)
	add_child(player)


func _spawn_cars() -> void:
	var cell := BLOCK + ROAD
	var half := GRID * cell * 0.5
	var road_coords: Array[float] = []
	for i in GRID - 1:
		road_coords.append(-half + cell * (i + 1) - ROAD * 0.5)
	for i in CAR_COUNT:
		var car := CAR_SCENE.instantiate()
		var along_x := rng.randf() > 0.5
		var lane: float = road_coords[rng.randi() % road_coords.size()]
		var offset: float = rng.randf_range(-half + 10.0, half - 10.0)
		if along_x:
			car.position = Vector3(offset, 1.2, lane + rng.randf_range(-3.0, 3.0))
			car.rotation.y = 0.0 if rng.randf() > 0.5 else PI
		else:
			car.position = Vector3(lane + rng.randf_range(-3.0, 3.0), 1.2, offset)
			car.rotation.y = PI * 0.5 if rng.randf() > 0.5 else -PI * 0.5
		add_child(car)


func _spawn_npcs() -> void:
	var cell := BLOCK + ROAD
	var half := GRID * cell * 0.5
	for i in NPC_COUNT:
		var npc := NPC_SCENE.instantiate()
		var gx := rng.randi() % GRID
		var gz := rng.randi() % GRID
		var cx: float = -half + cell * 0.5 + gx * cell
		var cz: float = -half + cell * 0.5 + gz * cell
		var side := rng.randi() % 4
		var along := rng.randf_range(-BLOCK * 0.5 + 2.0, BLOCK * 0.5 - 2.0)
		var edge := BLOCK * 0.5 - 1.2
		var local := Vector3.ZERO
		match side:
			0:
				local = Vector3(along, 0.0, -edge)
			1:
				local = Vector3(along, 0.0, edge)
			2:
				local = Vector3(-edge, 0.0, along)
			3:
				local = Vector3(edge, 0.0, along)
		npc.position = Vector3(cx + local.x, 1.0, cz + local.z)
		add_child(npc)


func _add_static_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	body.position = pos
	add_child(body)


func _add_visual_box(pos: Vector3, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	bm.material = mat
	mesh.mesh = bm
	mesh.position = pos
	add_child(mesh)
