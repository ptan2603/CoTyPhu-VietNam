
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
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	global_position = Vector3(-14.0, sqrt(392.0) * tan(deg_to_rad(34.0)), 14.0)
	look_at(Vector3.ZERO, Vector3.UP)
	size = 13.4
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()
	initial_transform = global_transform
	initial_size = size
	target_zoom = size


func _fit_board() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var aspect: float = viewport_size.x / maxf(viewport_size.y, 1.0)
	size = maxf(13.4, 21.5 / maxf(aspect, 0.1))


func reload_settings() -> void:
	# Camera is intentionally fixed; legacy settings remain compatible.
	pass
