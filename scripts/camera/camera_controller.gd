
extends Camera3D

@export var zoom_speed: float = 1.0
@export var min_zoom: float = 6.0
@export var max_zoom: float = 28.0

@export var pan_speed: float = 1.0
@export var rotation_speed: float = 60.0
@export var pan_limit: float = 8.0

var is_dragging: bool = false

var initial_transform: Transform3D
var initial_size: float

var target_zoom: float
var focus_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	reload_settings()
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	global_position = Vector3(-14.0, sqrt(392.0) * tan(deg_to_rad(40.0)), 14.0)
	look_at(Vector3.ZERO, Vector3.UP)
	size = 16.0
	initial_transform = global_transform
	initial_size = size
	target_zoom = size


func _process(delta: float) -> void:
	if get_tree().has_meta("local_menu_open"):
		is_dragging = false
		return
	# Zoom muot
	size = lerpf(
		size,
		target_zoom,
		minf(delta * 10.0, 1.0)
	)

	# Xoay camera
	var direction: float = 0.0

	if Input.is_physical_key_pressed(KEY_Q):
		direction += 1.0

	if Input.is_physical_key_pressed(KEY_E):
		direction -= 1.0

	if direction != 0.0:
		rotate_camera(
			direction * rotation_speed * delta
		)


func _input(event: InputEvent) -> void:
	if get_tree().has_meta("local_menu_open"):
		is_dragging = false
		return

	# Khoi phuc camera bang phim R
	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.physical_keycode == KEY_R:
				reset_camera()

	# Nhan va tha chuot phai
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			is_dragging = event.pressed

			get_viewport().set_input_as_handled()

	# Keo camera khi giu chuot phai
	if event is InputEventMouseMotion:
		if is_dragging:
			if Input.is_mouse_button_pressed(
				MOUSE_BUTTON_RIGHT
			):
				pan_camera(event.relative)

				get_viewport().set_input_as_handled()
			else:
				is_dragging = false


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().has_meta("local_menu_open"):
		is_dragging = false
		return

	# Zoom bang con lan chuot
	if event is InputEventMouseButton:

		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				target_zoom = clampf(
					target_zoom - zoom_speed,
					min_zoom,
					max_zoom
				)

		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				target_zoom = clampf(
					target_zoom + zoom_speed,
					min_zoom,
					max_zoom
				)


func pan_camera(mouse_delta: Vector2) -> void:
	var right: Vector3 = global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var viewport_height: float = maxf(
		get_viewport().get_visible_rect().size.y,
		1.0
	)

	var sensitivity: float = size / viewport_height
	var pitch_factor: float = maxf(absf(global_transform.basis.z.y), 0.1)

	var movement: Vector3 = (
		-right * mouse_delta.x
		+ forward * mouse_delta.y / pitch_factor
	) * sensitivity * pan_speed

	var new_focus: Vector3 = focus_point + movement

	new_focus.x = clampf(
		new_focus.x,
		-pan_limit,
		pan_limit
	)

	new_focus.z = clampf(
		new_focus.z,
		-pan_limit,
		pan_limit
	)

	global_position += new_focus - focus_point
	focus_point = new_focus


func rotate_camera(angle: float) -> void:
	var offset: Vector3 = global_position - focus_point

	offset = offset.rotated(
		Vector3.UP,
		deg_to_rad(angle)
	)

	global_position = focus_point + offset

	look_at(focus_point, Vector3.UP)


func reset_camera() -> void:
	global_transform = initial_transform

	focus_point = Vector3.ZERO

	size = initial_size
	target_zoom = initial_size

	is_dragging = false


func reload_settings() -> void:
	var settings: Dictionary = preload("res://scripts/ui/game_settings.gd").load_values()
	rotation_speed = float(settings["rotation"])
	zoom_speed = float(settings["zoom"])
