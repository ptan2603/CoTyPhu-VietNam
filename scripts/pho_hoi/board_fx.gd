extends Node3D

# All geometry is temporary and local. No dice RNG, collision or changes to tile data.
const V = preload("res://scripts/board/board_visuals.gd")
const GOLD := Color("#FFBF39")
const LIGHT := Color("#FFF3B9")
const SHADE := Color("#BC601D")
const MINT := Color("#74FFE0")
const SAND := Color("#F5CF98")
const BRICK := Color("#CC6942")
const IRON := Color("#475D77")
const MAX_FX := 18

func _group(id: StringName, where: Vector3) -> Node3D:
	if get_child_count() >= MAX_FX:
		var oldest := get_child(0)
		oldest.queue_free()
		remove_child(oldest)
	var node := Node3D.new()
	node.name = id
	add_child(node, true)
	node.global_position = where
	return node

func _box(parent: Node3D, dims: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := V.box(parent, dims, at, color)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece

func _coin(parent: Node3D) -> Node3D:
	var carrier := Node3D.new()
	parent.add_child(carrier)
	var face := Node3D.new()
	carrier.add_child(face)
	face.rotation.x = PI * 0.5
	for spec in [[0.149, 0.048, SHADE], [0.145, 0.053, LIGHT], [0.119, 0.057, GOLD]]:
		var part := V.cylinder(face, spec[0], spec[0], spec[1], Vector3.ZERO, spec[2], 24)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sign_y in [-1.0, 1.0]:
		var center := _box(face, Vector3(0.11, 0.014, 0.11), Vector3(0, sign_y * 0.029, 0), SHADE)
		center.rotation.y = PI / 4
		_box(face, Vector3(0.064, 0.016, 0.064), Vector3(0, sign_y * 0.034, 0), LIGHT).rotation.y = PI / 4
	return carrier

func coins(from: Vector3, to: Vector3, amount: int) -> void:
	if amount <= 0:
		return
	var root := _group(&"Payment", from)
	var travel := to - from
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera != null else Vector3.RIGHT
	var lift := clampf(0.62 + travel.length() * 0.095, 0.85, 1.95)
	# Send the arc toward the centre for destinations near the upper edge.
	if from.z - from.x < -6.0 or to.z - to.x < -6.0:
		lift *= 0.44
	var count := 3 if amount < 100 else (5 if amount < 500 else 7)
	var flight := clampf(0.48 + travel.length() * 0.024, 0.56, 0.89)
	var tween := root.create_tween().set_parallel(true)
	for i in count:
		var coin := _coin(root)
		coin.hide()
		var spread := (float(i) - (count - 1) * 0.5) * 0.12
		if travel.length() < 1.5:
			spread += 0.52
		tween.tween_method(_fly.bind(coin, travel, right * spread, lift, i), 0.0, 1.0, flight).set_delay(i * 0.092)
	tween.chain().tween_callback(root.queue_free)

func _fly(t: float, coin: Node3D, travel: Vector3, spread: Vector3, height: float, index: int) -> void:
	var arc := 4.0 * t * (1.0 - t)
	coin.visible = t > 0.0 and t < 1.0
	coin.position = travel * t + (Vector3.UP * height + spread) * arc
	coin.rotation = Vector3(-0.48, -PI * 0.25 + t * TAU + index * 0.34, 0.19)
	coin.scale = Vector3.ONE * maxf(0.005, minf(1.0, arc * 2.4))

func jail(token: Node3D) -> void:
	var root := _group(&"JailGate", token.global_position)
	root.scale = Vector3(0.83, 0.89, 0.83)
	var gate := Node3D.new()
	root.add_child(gate)
	gate.rotation.y = -PI / 4
	gate.position = Vector3(-0.155, 1.0, 0.155)
	for i in range(-2, 3):
		var x := i * 0.126
		_box(gate, Vector3(0.029, 0.56, 0.032), Vector3(x, 0.29, 0), IRON)
		_box(gate, Vector3(0.008, 0.54, 0.004), Vector3(x - 0.006, 0.29, 0.017), Color("#B7D6E6"))
	for y in [0.048, 0.56]:
		_box(gate, Vector3(0.57, 0.046, 0.05), Vector3(0, y, 0), IRON)
		_box(gate, Vector3(0.57, 0.009, 0.053), Vector3(0, y + 0.018, 0), SAND)
	_box(gate, Vector3(0.109, 0.105, 0.065), Vector3(0, 0.21, 0), GOLD)
	_box(gate, Vector3(0.026, 0.055, 0.069), Vector3(0, 0.21, 0), Color("#432F35"))
	var tween := root.create_tween()
	tween.tween_property(gate, "position:y", 0.0, 0.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(gate, "position:y", 0.065, 0.08)
	tween.tween_property(gate, "position:y", 0.0, 0.08)
	tween.tween_interval(0.69)
	tween.tween_property(gate, "scale", Vector3(1, 0.01, 1), 0.22)
	tween.tween_callback(root.queue_free)

func construction(point: Vector3, level: int, broken: bool) -> void:
	var root := _group(&"Rubble" if broken else &"Construction", point)
	var tween := root.create_tween().set_parallel(true)
	var count := 10 if broken else 8
	for i in count:
		var angle := i * 2.39996
		var dir := Vector3(cos(angle), 0.0, sin(angle))
		var size := 0.066 + 0.014 * (i % 3)
		var colors := [BRICK, SAND, IRON] if broken else [LIGHT, GOLD, MINT]
		var piece := _box(root, Vector3(size, size * (0.69 if broken else 1.9), size * 0.72), Vector3.ZERO, colors[i % 3])
		if not broken:
			_box(piece, Vector3(size * 1.65, size * 0.56, size * 0.65), Vector3.ZERO, colors[i % 3])
		piece.hide()
		var speed := 0.35 + 0.055 * (i % 4)
		var height := 0.25 + float(level) * 0.12 + (i % 3) * 0.083
		tween.tween_method(_scatter.bind(piece, dir, speed, height, broken), 0.0, 1.0, 0.56 + 0.056 * (i % 4)).set_delay(0.03 * i + (0.0 if broken else 0.12))
	tween.chain().tween_callback(root.queue_free)

func _scatter(t: float, piece: Node3D, dir: Vector3, speed: float, height: float, broken: bool) -> void:
	piece.visible = t < 1.0
	if broken:
		piece.position = dir * (0.13 + speed * t) + Vector3.UP * (0.04 + (height + 1.05 * t) * (1.0 - t))
		piece.rotation = Vector3(t * 6.0, dir.z + t * 4.1, t * 7.4)
	else:
		piece.position = dir * (0.32 + speed * t * 0.48) + Vector3.UP * (0.09 + height * t + 0.33 * sin(t * PI))
		piece.rotation = Vector3(-0.55, -PI * 0.25, t * PI * 0.55)
	piece.scale = Vector3.ONE * maxf(0.005, sin(PI * t) if not broken else (1.0 - smoothstep(0.62, 1.0, t)))

func clear() -> void:
	for child in get_children():
		child.hide()
		child.queue_free()

# The real token stays hidden. Only the local farewell is animated.
func farewell(token: PlayerToken, player: PlayerData) -> void:
	if not bool(Engine.get_meta("ctp_night_fx",true)): return
	var root := _group("Farewell",token.global_position+Vector3.UP*0.05)
	var guest := preload("res://scripts/pho_hoi/actor.gd").new()
	root.add_child(guest)
	guest.rotation.y = token.CAMERA_YAW
	guest.scale = token.actor.scale
	guest.setup(player.character_id,player.player_color,true)
	guest.react(guest.BANKRUPT)
	var fade := root.create_tween()
	fade.tween_interval(0.70)
	fade.tween_property(guest,"scale",Vector3.ONE*0.001,0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(root.queue_free)

func start_bonus(point: Vector3) -> void:
	if not bool(Engine.get_meta("ctp_night_fx",true)): return
	var root := _group("StartBonus",point+Vector3.UP*.10)
	var tween := root.create_tween().set_parallel(true)
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera else Vector3.RIGHT
	for i in 5:
		var coin := _coin(root)
		coin.hide()
		var drift := right*(i-2)*.28
		tween.tween_method(_fly.bind(coin,drift,drift*.25,1.04-absf(i-2)*.14,i),0.0,1.0,.76).set_delay(i*.058)
	tween.chain().tween_callback(root.queue_free)
