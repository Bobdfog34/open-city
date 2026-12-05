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
	Color(0.75, 0.72, 0.68),
	Color(0.55, 0.6, 0.65),
	Color(0.62, 0.55, 0.5),
	Color(0.5, 0.55, 0.6),
	Color(0.7, 0.65, 0.6),
	Color(0.45, 0.5, 0.55),
]

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 20261205
	_setup_environment()
	_build_ground()
	_build_city()
	_spawn_player()
	_spawn_cars()
	_spawn_npcs()


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.45, 0.75)
	sky_mat.sky_horizon_color = Color(0.7, 0.8, 0.9)
	sky_mat.ground_bottom_color = Color(0.15, 0.15, 0.17)
	sky_mat.ground_horizon_color = Color(0.6, 0.65, 0.7)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)


func _build_ground() -> void:
	_add_static_box(
		Vector3(0, -0.5, 0),
		Vector3(GROUND_SIZE, 1.0, GROUND_SIZE),
		Color(0.22, 0.22, 0.24)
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
				Color(0.55, 0.55, 0.57)
			)
			var count := rng.randi_range(1, 3)
			for i in count:
				var w := rng.randf_range(9.0, 17.0)
				var d := rng.randf_range(9.0, 17.0)
				var h := rng.randf_range(7.0, 32.0)
				var margin := 2.5
				var ex: float = maxf(BLOCK * 0.5 - margin - w * 0.5, 0.0)
				var ez: float = maxf(BLOCK * 0.5 - margin - d * 0.5, 0.0)
				var ox := rng.randf_range(-ex, ex)
				var oz := rng.randf_range(-ez, ez)
				var col: Color = PALETTE[rng.randi() % PALETTE.size()]
				col = col.darkened(rng.randf_range(0.0, 0.25))
				_add_static_box(
					Vector3(cx + ox, h * 0.5 + 0.16, cz + oz),
					Vector3(w, h, d),
					col
				)
	_build_road_dashes(road_coords, cell, half)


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
	var road_coords: Array[float] = [-84.0, -28.0, 28.0, 84.0]
	for i in CAR_COUNT:
		var car := CAR_SCENE.instantiate()
		var along_x := rng.randf() > 0.5
		var lane: float = road_coords[rng.randi() % road_coords.size()]
		var offset: float = clampf(rng.randf_range(-100.0, 100.0), -120.0, 120.0)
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
