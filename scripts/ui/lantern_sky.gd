extends Control
# Lanterns live in the margins. Draw them together and cap the animation at 30 Hz.
var time := 0.0
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < 0.033: return
	time += elapsed
	elapsed = 0.0
	queue_redraw()

func _draw() -> void:
	var scale_factor := size.y / 720.0
	for i in 22:
		var phase := fposmod(i * 0.618 + time * (0.023 + 0.004 * (i%4)), 1.0)
		var x := 0.015 + 0.10 * fposmod(i * 0.37, 1.0)
		if i%2 == 1: x = 1.0-x
		var p := Vector2(size.x*x+sin(i+time*0.6)*9.0, size.y*(1.0-phase))
		var r := (3.0 + i%6) * scale_factor
		var opacity := sin(phase * PI) * 0.86
		draw_circle(p,r*2.25,Color(1,0.51,0.08,opacity*0.08))
		draw_circle(p,r*1.5,Color(1,0.51,0.08,opacity*0.15))
		draw_circle(p,r,Color(1,0.36,0.12,opacity))
		draw_line(p-Vector2(0,r*0.8),p+Vector2(0,r*0.8),Color(1,0.88,0.45,opacity),r*0.8,true)
		draw_line(p+Vector2(0,r),p+Vector2(0,r*1.9),Color(1,0.70,0.2,opacity),1.4,true)
