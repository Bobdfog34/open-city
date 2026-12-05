extends CanvasLayer

var active := false
var move_vector := Vector2.ZERO
var firing := false
var weapon_index := 0

var _look_delta := Vector2.ZERO
var _jump_just := false
var _interact_just := false
var _joy_id := -1
var _look_id := -1
var _joy_base := Vector2.ZERO
var _look_last := Vector2.ZERO
var _buttons: Array[Control] = []
var _joy_visual: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	visible = active
	if active:
		_build_ui()


func _build_ui() -> void:
	var vp_size := get_viewport().get_visible_rect().size

	_joy_visual = _JoystickVisual.new()
	_joy_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_visual.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_joy_visual)

	var fire := _make_btn("FIRE", Vector2(110, 110))
	fire.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire.offset_left = -140
	fire.offset_top = -140
	fire.offset_right = -30
	fire.offset_bottom = -30
	fire.button_down.connect(func(): firing = true)
	fire.button_up.connect(func(): firing = false)
	add_child(fire)
	_buttons.append(fire)

	var jump := _make_btn("JUMP", Vector2(86, 86))
	jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump.offset_left = -250
	jump.offset_top = -130
	jump.offset_right = -164
	jump.offset_bottom = -44
	jump.button_down.connect(func(): _jump_just = true)
	add_child(jump)
	_buttons.append(jump)

	var enter := _make_btn("E", Vector2(86, 86))
	enter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	enter.offset_left = -250
	enter.offset_top = -240
	enter.offset_right = -164
	enter.offset_bottom = -154
	enter.button_down.connect(func(): _interact_just = true)
	add_child(enter)
	_buttons.append(enter)

	var w_container := HBoxContainer.new()
	w_container.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	w_container.offset_left = -260
	w_container.offset_top = 16
	w_container.offset_right = -16
	w_container.offset_bottom = 64
	w_container.add_theme_constant_override("separation", 8)
	add_child(w_container)
	for i in 3:
		var wb := _make_btn(str(i + 1), Vector2(56, 48))
		wb.pressed.connect(func(): weapon_index = i)
		w_container.add_child(wb)
		_buttons.append(wb)

	var hint := Label.new()
	hint.text = "джойстик — движение · свайп справа — камера"
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -280
	hint.offset_top = -36
	hint.offset_right = 280
	hint.offset_bottom = -10
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)


func _make_btn(text: String, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0.35)
	normal.set_corner_radius_all(24)
	normal.border_color = Color(1, 1, 1, 0.25)
	normal.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(1, 1, 1, 0.2)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	return b


func _over_button(pos: Vector2) -> bool:
	for b in _buttons:
		if is_instance_valid(b) and b.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not active:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			if _over_button(event.position):
				return
			if event.position.x < vp_size.x * 0.45 and _joy_id == -1:
				_joy_id = event.index
				_joy_base = event.position
				if _joy_visual:
					_joy_visual.set_base(event.position, true)
			elif _look_id == -1:
				_look_id = event.index
				_look_last = event.position
		else:
			if event.index == _joy_id:
				_joy_id = -1
				move_vector = Vector2.ZERO
				if _joy_visual:
					_joy_visual.set_base(Vector2.ZERO, false)
			elif event.index == _look_id:
				_look_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_id:
			var d: Vector2 = event.position - _joy_base
			d = d.limit_length(90.0)
			if _joy_visual:
				_joy_visual.set_knob(_joy_base + d)
			move_vector = Vector2(d.x / 90.0, -d.y / 90.0).limit_length(1.0)
		elif event.index == _look_id:
			_look_delta += event.position - _look_last
			_look_last = event.position


func consume_look() -> Vector2:
	var d := _look_delta
	_look_delta = Vector2.ZERO
	return d


func consume_jump() -> bool:
	var j := _jump_just
	_jump_just = false
	return j


func consume_interact() -> bool:
	var i := _interact_just
	_interact_just = false
	return i


class _JoystickVisual extends Control:
	var _base := Vector2.ZERO
	var _knob := Vector2.ZERO
	var _on := false

	func set_base(p: Vector2, on: bool) -> void:
		_base = p
		_knob = p
		_on = on
		queue_redraw()

	func set_knob(p: Vector2) -> void:
		_knob = p
		queue_redraw()

	func _draw() -> void:
		if not _on:
			return
		draw_circle(_base, 90.0, Color(1, 1, 1, 0.12))
		draw_arc(_base, 90.0, 0, TAU, 48, Color(1, 1, 1, 0.3), 2.0)
		draw_circle(_knob, 40.0, Color(1, 1, 1, 0.35))
