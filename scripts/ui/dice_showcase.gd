extends Control
const Dice = preload("res://scripts/ui/dice_stage.gd")
var view := Dice.new()
var motion: Tween

func _ready() -> void:
	add_child(view)
	view.skip_requested.connect(skip)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var zoom := minf(size.x/Dice.EXTENT.x,size.y/Dice.EXTENT.y)
	view.scale = Vector2.ONE*zoom
	view.position = ((size-Dice.EXTENT*zoom)*0.5).round()

func roll(a: int,b: int,mode: int,sound := true) -> void:
	if motion and motion.is_valid(): motion.kill()
	view.start(a,b,mode,sound,true)
	if view.reduced:
		view.finish()
		return
	motion = create_tween()
	motion.tween_method(view.advance,0.0,1.0,Dice.SECONDS[view.mode])
	motion.tween_callback(view.finish)

func skip() -> void:
	if view.landed: return
	if motion and motion.is_valid(): motion.kill()
	view.finish(true)
