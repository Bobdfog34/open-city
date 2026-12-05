extends CharacterBody3D

const WALK_SPEED := 1.8
const FLEE_SPEED := 5.0
const PICK_RADIUS := 18.0
const CITY_LIMIT := 135.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var hp := 100
var dead := false
var state := "wander"
var state_time := 0.0
var target := Vector3.ZERO
var flee_from := Vector3.ZERO
var base_color := Color.WHITE
var mat: StandardMaterial3D
var t := 0.0

@onready var mesh: MeshInstance3D = $Mesh


func _ready() -> void:
	add_to_group("npcs")
	mat = StandardMaterial3D.new()
	base_color = Color.from_hsv(randf(), randf_range(0.25, 0.5), randf_range(0.55, 0.95))
	mat.albedo_color = base_color
	mesh.material_override = mat
	_pick_target()


func _physics_process(delta: float) -> void:
	if dead:
		return
	t += delta
	if not is_on_floor():
		velocity.y -= gravity * delta
	var speed := WALK_SPEED
	if state == "flee":
		state_time -= delta
		speed = FLEE_SPEED
		var away := global_position - flee_from
		away.y = 0.0
		if away.length_squared() < 0.01:
			away = Vector3.FORWARD
		target = global_position + away.normalized() * 12.0
		if state_time <= 0.0:
			state = "wander"
			_pick_target()
	elif state == "wander":
		if global_position.distance_to(target) < 1.2:
			_pick_target()
	var dir := target - global_position
	dir.y = 0.0
	if dir.length() < 0.3:
		dir = Vector3.ZERO
	else:
		dir = dir.normalized()
		if _blocked(dir):
			_pick_target()
			dir = Vector3.ZERO
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()
	if dir.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(delta * 6.0, 1.0))
		mesh.position.y = sin(t * 9.0) * 0.05
	else:
		mesh.position.y = 0.0


func _blocked(dir: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 1.8)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _pick_target() -> void:
	var angle := randf() * TAU
	var dist := randf_range(4.0, PICK_RADIUS)
	var p := global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
	p.x = clampf(p.x, -CITY_LIMIT, CITY_LIMIT)
	p.z = clampf(p.z, -CITY_LIMIT, CITY_LIMIT)
	target = p


func take_damage(amount: float, attacker: Node = null) -> void:
	if dead:
		return
	hp -= int(amount)
	if attacker:
		state = "flee"
		state_time = 4.0
		flee_from = attacker.global_position
	mat.albedo_color = Color(0.9, 0.1, 0.1)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color", base_color, 0.35)
	if hp <= 0:
		_die()


func _die() -> void:
	dead = true
	velocity = Vector3.ZERO
	$Collision.disabled = true
	var tw := create_tween()
	var fall := PI * 0.5 * (1.0 if randf() > 0.5 else -1.0)
	tw.tween_property(self, "rotation", Vector3(fall, rotation.y, 0.0), 0.35)
	tw.tween_interval(2.5)
	tw.tween_callback(queue_free)
