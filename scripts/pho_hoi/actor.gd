extends Node3D

const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
var head: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var phase := 0.0
var gesture_time := 0.0
var celebrating := false
var wave := 0.0
var cheer := 0.0
var step := 0.0
var walking := false
var marching := false
var mood := 0
var reaction_time := 0.0
var reaction_length := 0.0
const GAIN := 1
const LOSS := 2
const JAILED := 3
var floor_y := 0.0
var tilt := 0.0

func setup(index: int, color: Color, on_board: bool) -> void:
	var model := Catalog.model(Catalog.CAST[index], color)
	add_child(model)
	head = model.get_node("Head")
	arm_l = model.get_node("ArmL")
	arm_r = model.get_node("ArmR")
	leg_l = model.get_node("LegL")
	leg_r = model.get_node("LegR")
	phase = index * 0.47
	floor_y = position.y
	tilt = -0.20 if on_board else 0.0

func react(kind: int) -> void:
	if mood == JAILED and reaction_time > 0.0 and kind != JAILED:
		return
	mood = kind
	reaction_length = 1.65 if kind == JAILED else (1.12 if kind == LOSS else 0.96)
	reaction_time = reaction_length
	gesture_time = 0.0

func gesture(win: bool = false, duration: float = 1.6) -> void:
	celebrating = win
	gesture_time = duration

func stride(progress: float) -> void:
	walking = progress > 0.0 and progress < 1.0
	step = sin(progress * TAU) if walking else 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree() or head == null:
		return
	phase += delta
	gesture_time = maxf(gesture_time - delta, 0.0)
	# Keep reactions queued while the player is travelling past START.
	if not marching:
		reaction_time = maxf(0.0, reaction_time - delta)
	if reaction_time <= 0.0:
		mood = 0
	var gesturing := not walking and not marching and mood == 0 and gesture_time > 0.0
	wave = move_toward(wave, 1.0 if gesturing and not celebrating else 0.0, delta * 4.0)
	cheer = move_toward(cheer, 1.0 if gesturing and celebrating else 0.0, delta * 4.0)
	var breath := sin(phase * 2.55)
	var jump := clampf((fmod(phase, 1.22) - 0.22) / 0.63, 0.0, 1.0)
	var lift := 4.0 * jump * (1.0 - jump) * cheer
	position.y = floor_y + scale.y * 0.26 * lift
	head.position.y = 1.158 + breath * 0.013
	head.rotation = Vector3(tilt, 0.055 * sin(phase * 1.8), 0.016 * breath + wave * 0.078 + lift * 0.06)
	leg_l.rotation.x = 0.47 * step + 0.20 * lift
	leg_r.rotation.x = -leg_l.rotation.x
	arm_l.rotation.x = -0.34 * step - 0.56 * wave
	arm_r.rotation.x = 0.25 * step
	arm_l.rotation.z = -wave * (1.72 + 0.26 * sin(phase * 9.0)) - 0.032 - 0.02 * breath - cheer * (1.04 + 0.79 * lift)
	arm_r.rotation.z = 0.026 + 0.014 * breath + cheer * (0.72 + 0.66 * lift)
	var swing := 0.06 * step
	rotation.z = swing
	if mood == 0 or marching:
		return
	var t := 1.0 - reaction_time / reaction_length
	var weight := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.66, 1.0, t))
	if mood == GAIN:
		# Two diminishing hops. The display base stays on the board.
		var u := clampf(t / 0.42, 0.0, 2.0)
		var hop := fmod(u, 1.0)
		position.y += scale.y * 4.0 * hop * (1.0 - hop) * (0.32 if u < 1.0 else 0.16)
		arm_l.rotation.z -= 1.94 * weight
		arm_r.rotation.z += 1.12 * weight
		head.rotation.z += weight * sin(t * TAU) * 0.16
		head.rotation.x -= 0.11 * weight
	else:
		var jailed := mood == JAILED
		head.rotation.x += (0.44 if jailed else 0.32) * weight
		head.rotation.y += sin(t * TAU * 2.5) * 0.29 * weight
		head.position.y -= 0.045 * weight
		arm_l.rotation.x -= weight * (1.14 if jailed else 0.38)
		arm_r.rotation.x -= weight * (1.14 if jailed else 0.38)
		rotation.z += weight * (sin(t * TAU * 4.0) * 0.058 if jailed else -0.085)
