extends Camera3D

const Settings = preload("res://scripts/ui/game_settings.gd")
var initial_transform: Transform3D
var initial_size: float
var enabled := true
var tracked: Node3D
var motion: Tween
var weight := 0.0
var focus := Vector3.ZERO

func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	global_position = Vector3(-14.0, sqrt(392.0) * tan(deg_to_rad(34.0)), 14.0)
	look_at(Vector3.ZERO, Vector3.UP)
	initial_transform = global_transform
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()
	set_process(false)
	reload_settings()

func _fit_board() -> void:
	var view := get_viewport().get_visible_rect().size
	initial_size = maxf(13.4, 21.5 / maxf(view.aspect(), 0.1))
	_frame(weight)

func reload_settings() -> void:
	enabled = Settings.load_values().follow_camera
	if not enabled: reset_view()

func _cancel() -> void:
	if motion != null and motion.is_valid(): motion.kill()

func reset_view() -> void:
	_cancel()
	tracked = null
	set_process(false)
	_frame(0.0)

func _frame(amount: float) -> void:
	weight = amount
	size = initial_size * lerpf(1.0, 0.57, amount)
	global_position = initial_transform.origin + focus * (amount * 0.98) - initial_transform.basis.y * (0.6 * amount)

func _process(delta: float) -> void:
	if not is_instance_valid(tracked):
		release_token()
		return
	# Track the footprint, not the hop. Ease around the four corners.
	var point := tracked.global_position
	point.y = 0.42
	focus = focus.lerp(point, 1.0 - exp(-14.0 * delta))
	_frame(weight)

func follow(token: Node3D, introduction := false) -> void:
	if not enabled or not is_instance_valid(token): return
	_cancel()
	if is_zero_approx(weight):
		focus = token.global_position
		focus.y = 0.42
	tracked = token
	set_process(true)
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_frame, weight, 1.0, 0.61 if introduction else 0.38)
	if introduction:
		_welcome(token)
		motion.tween_interval(0.43)
		motion.tween_method(_frame, 1.0, 0.0, 0.62)
		motion.tween_callback(_finish)

func release_token() -> void:
	if not is_processing(): return
	_cancel()
	_finish()
	motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_method(_frame, weight, 0.0, 0.48)

func _finish() -> void:
	set_process(false)
	tracked = null

func _welcome(token: Node3D) -> void:
	# Local only. A pair of expanding gold rings marks the opening seat.
	for i in 2:
		var pulse := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.39
		ring.outer_radius = 0.425
		ring.rings = 40
		ring.ring_segments = 6
		pulse.mesh = ring
		var gold := StandardMaterial3D.new()
		gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gold.albedo_color = Color("#ffcf63")
		pulse.material_override = gold
		get_parent().add_child(pulse)
		pulse.global_position = token.global_position + Vector3.UP * 0.08
		pulse.visible = false
		var t := pulse.create_tween()
		t.tween_interval(0.12 + i * 0.24)
		t.tween_callback(pulse.show)
		t.tween_property(pulse,"scale",Vector3.ONE * 2.4,0.83).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(gold,"albedo_color:a",0.0,0.83)
		t.tween_callback(pulse.queue_free)
