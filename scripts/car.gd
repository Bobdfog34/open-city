extends VehicleBody3D

const MAX_STEER := 0.5
const ENGINE_FORCE := 250.0
const REVERSE_FORCE := 150.0
const MAX_BRAKE := 40.0
const MAX_SPEED := 32.0
const PARK_BRAKE := 8.0

var controlled := false
var player: Node3D = null


func _ready() -> void:
	add_to_group("cars")
	body_entered.connect(_on_body_entered)
	brake = PARK_BRAKE


func set_controlled(on: bool, p: Node3D = null) -> void:
	controlled = on
	player = p
	if not on:
		engine_force = 0.0
		brake = PARK_BRAKE


func _physics_process(delta: float) -> void:
	if not controlled:
		brake = PARK_BRAKE
		return
	var throttle := Input.get_action_strength("move_forward")
	var reverse := Input.get_action_strength("move_back")
	var steer_input := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var touch := _touch_ui()
	if touch and touch.active and touch.move_vector.length() > 0.15:
		throttle += maxf(touch.move_vector.y, 0.0)
		reverse += maxf(-touch.move_vector.y, 0.0)
		steer_input += -touch.move_vector.x
	throttle = clampf(throttle, 0.0, 1.0)
	reverse = clampf(reverse, 0.0, 1.0)
	steer_input = clampf(steer_input, -1.0, 1.0)
	steering = lerpf(steering, steer_input * MAX_STEER, minf(delta * 5.0, 1.0))
	var fwd_speed := -linear_velocity.dot(global_transform.basis.z)
	var speed := linear_velocity.length()
	if throttle > 0.0:
		brake = 0.0
		engine_force = -_assisted(speed, ENGINE_FORCE) * throttle
	elif reverse > 0.0:
		if fwd_speed > 1.5:
			engine_force = 0.0
			brake = MAX_BRAKE
		else:
			brake = 0.0
			engine_force = _assisted(speed, REVERSE_FORCE) * reverse
	else:
		engine_force = 0.0
		brake = 1.0


func _touch_ui() -> Node:
	return get_node_or_null("/root/TouchUI")


func _assisted(speed: float, base: float) -> float:
	if speed >= MAX_SPEED:
		return 0.0
	if speed > 0.5 and speed < 5.0:
		return clampf(base * 5.0 / speed, 0.0, base * 2.5)
	return base


func _on_body_entered(body: Node) -> void:
	if body.has_method("take_damage"):
		var impact := linear_velocity.length()
		if impact > 5.0:
			body.take_damage(impact * 5.0, self)
