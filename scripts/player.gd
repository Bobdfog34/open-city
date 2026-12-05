extends CharacterBody3D

const SPEED := 6.5
const JUMP_VELOCITY := 5.0
const MOUSE_SENS := 0.0025
const SHOOT_DAMAGE := 34.0
const SHOOT_RANGE := 250.0
const SHOOT_COOLDOWN := 0.14
const ENTER_DIST := 4.5
const PITCH_MIN := -1.2
const PITCH_MAX := 0.55

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var hp := 100
var pitch := -0.25
var shoot_cd := 0.0
var spawn_point := Vector3.ZERO
var in_car: VehicleBody3D = null

@onready var pivot: Node3D = $CameraPivot
@onready var cam: Camera3D = $CameraPivot/SpringArm/Camera
@onready var shape: CollisionShape3D = $Collision
@onready var hp_label: Label = $HUD/HPLabel
@onready var hint_label: Label = $HUD/HintLabel
@onready var controls_label: Label = $HUD/ControlsLabel


func _ready() -> void:
	spawn_point = global_position
	pivot.rotation.x = pitch
	var touch := DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch else Input.MOUSE_MODE_CAPTURED
	if touch:
		controls_label.visible = false
	else:
		controls_label.visible = true
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if in_car:
			pivot.rotation.y -= event.relative.x * MOUSE_SENS
		else:
			rotate_y(-event.relative.x * MOUSE_SENS)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
		pivot.rotation.x = pitch
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	shoot_cd -= delta
	_apply_touch_camera()
	if in_car:
		_follow_car()
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	if Input.is_action_just_pressed("jump") or (active_touch() and TouchUI.consume_jump()):
		if is_on_floor():
			velocity.y = JUMP_VELOCITY
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if active_touch() and TouchUI.move_vector.length() > 0.15:
		v = TouchUI.move_vector
	var local := Vector3(v.x, 0.0, -v.y)
	var dir := (transform.basis * local).normalized() if v.length() > 0.1 else Vector3.ZERO
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	move_and_slide()
	if Input.is_action_just_pressed("interact") or (active_touch() and TouchUI.consume_interact()):
		_try_interact()
	var want_shoot := Input.is_action_pressed("shoot") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if active_touch() and TouchUI.firing:
		want_shoot = true
	if want_shoot and shoot_cd <= 0.0 and not in_car:
		shoot_cd = SHOOT_COOLDOWN
		_shoot()
	_update_hint()


func active_touch() -> bool:
	return TouchUI != null and TouchUI.active


func _apply_touch_camera() -> void:
	if not active_touch():
		return
	var ld := TouchUI.consume_look()
	if ld == Vector2.ZERO:
		return
	if in_car:
		pivot.rotation.y -= ld.x * MOUSE_SENS
	else:
		rotate_y(-ld.x * MOUSE_SENS)
	pitch = clampf(pitch - ld.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	pivot.rotation.x = pitch


func _follow_car() -> void:
	global_position = in_car.global_position
	rotation.y = in_car.rotation.y
	velocity = Vector3.ZERO


func _try_interact() -> void:
	if in_car:
		_exit_car()
		return
	var car := _nearest_car()
	if car:
		_enter_car(car)


func _nearest_car() -> VehicleBody3D:
	var best: VehicleBody3D = null
	var best_d := ENTER_DIST
	for c in get_tree().get_nodes_in_group("cars"):
		if c is VehicleBody3D:
			var d := global_position.distance_to(c.global_position)
			if d < best_d:
				best_d = d
				best = c
	return best


func _enter_car(car: VehicleBody3D) -> void:
	in_car = car
	car.set_controlled(true, self)
	shape.disabled = true
	visible = false
	velocity = Vector3.ZERO
	global_position = car.global_position
	rotation.y = car.rotation.y
	pivot.rotation.y = 0.0


func _exit_car() -> void:
	var car := in_car
	in_car = null
	car.set_controlled(false, self)
	var side: Vector3 = car.global_transform.basis.x * 2.4
	global_position = car.global_position + side + Vector3.UP * 0.3
	rotation.y = car.rotation.y
	pivot.rotation.y = 0.0
	shape.disabled = false
	visible = true
	velocity = Vector3.ZERO


func _shoot() -> void:
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var to := from + dir * SHOOT_RANGE
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := to
	if not hit.is_empty():
		end = hit.position
		var col = hit.collider
		if col and col.has_method("take_damage"):
			col.take_damage(SHOOT_DAMAGE, self)
	_spawn_tracer(from, end)


func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_LINES)
	m.surface_set_color(Color(1.0, 0.9, 0.35))
	m.surface_add_vertex(a)
	m.surface_set_color(Color(1.0, 0.9, 0.35, 0.15))
	m.surface_add_vertex(b)
	m.surface_end()
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mi.material_override = mat
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	parent.add_child(mi)
	get_tree().create_timer(0.06).timeout.connect(mi.queue_free)


func take_damage(amount: float, _attacker: Node = null) -> void:
	hp = maxi(hp - int(amount), 0)
	_update_hud()
	if hp <= 0:
		_respawn()


func _respawn() -> void:
	if in_car:
		_exit_car()
	hp = 100
	global_position = spawn_point + Vector3.UP
	velocity = Vector3.ZERO
	_update_hud()


func _update_hud() -> void:
	hp_label.text = "HP: %d" % hp


func _update_hint() -> void:
	var e_key := "E" if not active_touch() else "E (кнопка)"
	if in_car:
		hint_label.text = "%s — выйти из машины" % e_key
	elif _nearest_car():
		hint_label.text = "%s — сесть в машину" % e_key
	else:
		hint_label.text = ""
