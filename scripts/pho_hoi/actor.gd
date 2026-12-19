extends Node3D

const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
const DISTRICT := 4
const BANKRUPT := 5
const PURCHASE := 6
const BUILD := 7
const PENALTY := 8
const Spark = preload("res://scripts/pho_hoi/signature_fx.gd")
var spark: Spark
var idle_elapsed := 0.0

func _effects(t: float, power: float, dizzy := false) -> void:
	if power <= 0.015 or not Engine.get_meta("ctp_night_fx",true):
		if spark: spark.hide()
		return
	if not is_instance_valid(spark):
		spark = Spark.new()
		add_child(spark)
		spark.setup(identity)
	spark.show_pose(t,dizzy,power)

var model: Node3D
var identity := 0
var running := false
var foot := 1.0
var routine := 0.0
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
var was_idle := false

func setup(index: int, color: Color, on_board: bool) -> void:
	identity = index
	model = Catalog.model(Catalog.CAST[index], color)
	add_child(model)
	head = model.get_node("Head")
	arm_l = model.get_node("ArmL")
	arm_r = model.get_node("ArmR")
	leg_l = model.get_node("LegL")
	leg_r = model.get_node("LegR")
	phase = index * 0.47
	floor_y = position.y
	tilt = -0.20 if on_board else 0.0

func change_preview(index: int, color: Color) -> void:
	reset_pose()
	remove_child(model)
	model.queue_free()
	if spark:
		spark.queue_free()
		spark = null
	position.y = floor_y
	setup(index,color,true)

# Room gestures are cosmetic and always yield to gameplay animations.
var sticker := -1
var social_time := 0.0
const GREETING_LENGTH := 1.45

func greet(index:int) -> void:
	if index<0 or index>7 or marching or walking or mood!=0 or is_inf(gesture_time): return
	sticker = index
	social_time = GREETING_LENGTH
	gesture_time = 0.0
	wave = 0.0
	cheer = 0.0

func reset_pose() -> void:
	social_time = 0.0
	gesture_time = 0.0
	mood = 0
	reaction_time = 0.0
	marching = false
	celebrating = false
	wave = 0.0
	cheer = 0.0
	was_idle = false
	stride(0.0)
	_process(0.0)

func react(kind: int) -> void:
	if kind <= 0 or kind > PENALTY: return
	if mood in [JAILED, DISTRICT, BANKRUPT] and kind in [GAIN, LOSS, PENALTY, PURCHASE, BUILD]:
		return
	social_time = 0.0
	mood = kind
	reaction_length = [0.0,0.96,1.12,1.65,1.55,1.06,1.16,1.38,1.26][kind]
	reaction_time = reaction_length
	gesture_time = 0.0
	cheer = 0.0
	wave = 0.0

func gesture(win: bool = false, duration: float = 1.6) -> void:
	social_time = 0.0
	celebrating = win
	gesture_time = duration
	routine = 0.0
	cheer = 0.0
	wave = 0.0

func victory() -> void:
	reset_pose()
	gesture(true, INF)

func begin_step(fast: bool) -> void:
	foot = -foot if marching else 1.0
	running = fast
	social_time = 0.0
	marching = true
	gesture_time = 0.0
	cheer = 0.0
	wave = 0.0

func stride(progress: float) -> void:
	walking = progress > 0.0 and progress < 1.0
	step = foot * sin(progress * PI) if walking else 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree() or head == null:
		return
	phase += delta
	routine += delta
	gesture_time = maxf(gesture_time - delta, 0.0)
	# Defer reactions until the token finishes crossing START.
	if not marching:
		reaction_time = maxf(0.0, reaction_time - delta)
	if reaction_time <= 0.0:
		mood = 0
	var motion := walking or marching
	var gesturing := not motion and mood == 0 and gesture_time > 0.0
	wave = move_toward(wave, 1.0 if gesturing and not celebrating else 0.0, delta * 5.0)
	cheer = move_toward(cheer, 1.0 if gesturing and celebrating else 0.0, delta * 5.0)
	social_time = maxf(0.0,social_time-delta)
	var idle := social_time==0.0 and not motion and mood == 0 and wave == 0.0 and cheer == 0.0
	idle_elapsed += delta
	if idle and was_idle and tilt != 0.0 and idle_elapsed < 0.041: return
	idle_elapsed = 0.0
	var breath := sin(phase * (2.34+identity*0.065))
	if spark and spark.visible and (motion or (mood == 0 and cheer == 0.0) or mood in [LOSS,BANKRUPT]): spark.hide()
	head.position.y = 1.158 + breath * 0.013
	head.rotation = Vector3(tilt,0.055*sin(phase*1.8),0.016*breath)
	arm_l.rotation.z = -0.032 - 0.02*breath
	arm_r.rotation.z = 0.026 + 0.014*breath
	var continuing := idle and was_idle
	was_idle = idle
	if idle:
		var look := smoothstep(0.56,1.0,sin(phase*1.29))
		head.rotation.y += look*(0.18 if identity%2==0 else -0.18)
		head.rotation.z += 0.049*look
		head.position.y += 0.012*breath
		arm_l.rotation.z -= 0.052*look
		arm_r.rotation.z += 0.052*look
		model.rotation.z = 0.015*breath
	if continuing:
		return
	position.y = floor_y
	if walking and tilt == 0.0:
		position.y += absf(step)*(0.145 if running else 0.075)
	model.rotation = Vector3(0,0,0.015*breath if idle else 0.0)
	leg_l.rotation.x = 0.0
	leg_r.rotation.x = 0.0
	arm_l.rotation.y = 0.0
	arm_r.rotation.y = 0.0
	arm_l.rotation.x = 0.0
	arm_r.rotation.x = 0.0
	if motion:
		var swing := step * (0.96 if running else 0.63)
		head.position.y += absf(step)*0.043
		head.rotation.z -= 0.076*step
		arm_l.rotation.z -= absf(step)*0.23
		arm_r.rotation.z += absf(step)*0.23
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
		arm_l.rotation.x = -swing * 0.82
		arm_r.rotation.x = swing * 0.82
		model.rotation = Vector3(0.14 if running else 0.05,0.13*step,0.055*step)
		head.rotation.x -= model.rotation.x * 0.75
	elif mood:
		_reaction(1.0 - reaction_time / reaction_length)
	elif social_time>0.0:
		_greeting(1.0-social_time/GREETING_LENGTH)
	elif cheer > 0.0:
		var beat := fmod(routine,1.6)/1.6
		_dance(beat,cheer)
		_effects(beat,cheer*sin(beat*PI))
		if is_inf(gesture_time):
			head.rotation.z += 0.13*sin(beat*TAU)
			position.y += scale.y*0.13*pow(sin(beat*TAU),2)
	elif wave > 0.0:
		head.rotation.z += wave * 0.078
		arm_l.rotation.x = -0.56 * wave
		arm_l.rotation.z -= wave * (1.72 + 0.26*sin(phase*9.0))

func _reaction(t: float) -> void:
	var w := smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.66,1.0,t))
	var a := TAU*t
	match mood:
		PURCHASE, BUILD:
			# Wind up, jump, and settle. Purchases wave one arm. Upgrades lift both.
			var hop := clampf((t-0.14)/0.58,0.0,1.0)
			var jump := 4.0*hop*(1.0-hop)
			var spring := sin(PI*clampf(t/0.16,0.0,1.0))
			head.position.y -= spring*0.076
			model.rotation.x = spring*0.13
			position.y += scale.y*jump*(0.34 if mood == BUILD else 0.23)
			model.rotation.y = TAU*smoothstep(0.16,0.73,t) if mood==BUILD else 0.26*sin(a)*w
			arm_l.rotation.z -= w*(1.85+0.27*sin(a*2))
			arm_r.rotation.z += w*(2.01 if mood==BUILD else 0.55)
			leg_r.rotation.x = -0.64*jump
			head.rotation.z += 0.16*sin(a)*w
			_effects(t,w)
		GAIN:
			_effects(t,w)
			var u := clampf(t/0.42,0.0,2.0)
			var hop := fmod(u,1.0)
			position.y += scale.y * 4.0*hop*(1.0-hop)*(0.29 if u<1.0 else 0.13)
			arm_l.rotation.z -= 1.94*w
			arm_r.rotation.z += 1.12*w
			head.rotation.z += w*sin(a)*0.16
			head.rotation.x -= 0.11*w
		LOSS:
			head.rotation.x += 0.43*w
			head.position.y -= 0.093*w
			model.rotation.x = 0.13*w
			head.rotation.y += sin(a*2.5)*0.32*w
			model.rotation.z -= 0.10*w
			arm_l.rotation.x = -0.52*w
			arm_r.rotation.x = -0.52*w
		JAILED, PENALTY:
			_effects(t,w,true)
			head.rotation.y += 0.28*sin(a*3)*w
			head.rotation.z += 0.18*cos(a*3)*w
			head.rotation.x += 0.37*w
			head.position.y -= 0.05*w
			arm_l.rotation.x = -1.65*w
			arm_r.rotation.x = -1.65*w
			model.rotation.z = sin(a*4.0)*0.075*w
		DISTRICT:
			_effects(t,w)
			model.rotation.y = TAU*smoothstep(0.10,0.77,t)
			position.y += scale.y*0.28*sin(PI*t)
			arm_l.rotation.z -= 2.10*w
			arm_r.rotation.z += 2.10*w
			leg_l.rotation.x = 0.5*sin(a)*w
			leg_r.rotation.x = -leg_l.rotation.x
		BANKRUPT:
			var bow := smoothstep(0.08,0.64,t)
			model.rotation.x = 0.53*bow
			head.rotation.x += 0.29*bow
			arm_l.rotation.x = -0.94*bow
			arm_r.rotation.x = -0.94*bow
			head.rotation.y += sin(a*2.5)*0.20*bow

# Motion stays local to the model, independent of the camera and token yaw.
func _dance(t: float, strength: float) -> void:
	var w := strength*smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.85,1.0,t))
	var beat := sin(t*TAU*2.0)
	var hop := absf(beat)
	var raise_l := 1.2
	var raise_r := 1.2
	var lift := 0.0
	match identity:
		0: # Bé Dứa
			raise_l = 2.0+0.28*beat
			raise_r = 0.65
			lift = 0.23*hop
			model.rotation.z = -0.13*w
		1:
			model.rotation.y = 0.67*beat*w
			raise_r = 2.06
			head.rotation.z += 0.21*w
			leg_l.rotation.x = 0.40*hop*w
		2:
			raise_l = 1.35+0.8*beat
			raise_r = 1.35-0.8*beat
			model.rotation.z = 0.20*beat*w
			leg_r.rotation.x = 0.48*beat*w
		3:
			lift = 0.28*hop
			raise_l = 2.2*hop
			raise_r = raise_l
			leg_l.rotation.x = 0.52*w*beat
			leg_r.rotation.x = -leg_l.rotation.x
		4:
			model.rotation.x = 0.32*hop*w
			arm_l.rotation.x = -1.28*w
			arm_r.rotation.x = -1.28*w
			raise_l = 0.18+hop*0.52
			raise_r = raise_l
		5:
			model.rotation.y = TAU*smoothstep(0.19,0.69,t)
			lift = 0.27*sin(t*PI)
			leg_r.rotation.x = -1.02*w
			raise_l = 1.65
			raise_r = 0.52
		6:
			var snap := tanh(4.0*beat)
			raise_l = 1.05+0.82*snap
			raise_r = 1.05-0.82*snap
			head.rotation.y = 0.49*snap*w
			model.rotation.z = 0.14*w*snap
		7:
			raise_l = 0.34
			raise_r = 0.34
			arm_l.rotation.x = (-1.52+0.55*beat)*w
			arm_r.rotation.x = (-1.52-0.55*beat)*w
			head.rotation.z += 0.24*beat*w
			lift = 0.10*hop
	position.y += scale.y*lift*w
	arm_l.rotation.z -= raise_l*w
	arm_r.rotation.z += raise_r*w

func _greeting(t:float) -> void:
	var w := smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.73,1.0,t))
	var swing := sin(t*TAU*2.5)*w
	match sticker:
		0:
			arm_l.rotation.z -= 2.02*w + 0.42*swing
			arm_l.rotation.x = -0.59*w
			head.rotation.z += 0.15*w
		1:
			var tap := pow(absf(sin(t*TAU*2.1)),3.0)*w
			arm_l.rotation.x = -1.33*w
			arm_r.rotation.x = -1.33*w
			arm_l.rotation.y = 0.73*tap-0.23*w
			arm_r.rotation.y = -arm_l.rotation.y
			head.rotation.x += 0.12*tap
		2:
			model.rotation.x = 0.23*w+0.13*swing
			head.rotation.x -= 0.25*w
			head.position.y += 0.07*swing
			arm_l.rotation.x = -0.93*w
			arm_r.rotation.x = -0.93*w
			arm_l.rotation.z += 0.51*w
			arm_r.rotation.z -= 0.51*w
		3:
			var u := clampf((t-0.06)/0.47,0,1)
			position.y += scale.y*0.41*4.0*u*(1.0-u)
			head.rotation.x -= 0.3*w
			arm_l.rotation.z -= 1.78*w
			arm_r.rotation.z += 1.78*w
		4:
			model.rotation.z = 0.27*swing
			head.rotation.y += 0.38*swing
			arm_l.rotation.z -= 1.63*w+0.39*swing
			arm_r.rotation.z += 1.63*w-0.39*swing
			leg_l.rotation.x = -0.39*swing
			leg_r.rotation.x = 0.39*swing
		5:
			head.rotation.z += 0.24*w
			var open := smoothstep(0.34,0.58,t)*w
			arm_l.rotation.x = -1.48*(w-open)
			arm_r.rotation.x = arm_l.rotation.x
			arm_l.rotation.z += 0.7*w-2.22*open
			arm_r.rotation.z -= 0.7*w-2.22*open
			position.y += scale.y*0.16*sin(PI*t)*open
		6:
			model.rotation.x = 0.13*w
			head.rotation.x += 0.31*w
			head.rotation.y += 0.31*swing
			arm_r.rotation.x = -1.8*w
			arm_r.rotation.z += 0.85*w
		7:
			var hop := fmod(2.0*t,1.0)
			position.y += scale.y*0.31*4.0*hop*(1.0-hop)*w
			arm_l.rotation.z -= 1.88*w+0.42*swing
			arm_r.rotation.z += 1.88*w-0.42*swing
			model.rotation.y = 0.33*swing
