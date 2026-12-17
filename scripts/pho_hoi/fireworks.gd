extends Control

# The result screen is opaque. Keep the bursts in its top corners, away from controls.
const BURSTS := [
	[0.0, 0.16, 0.19, Color("#FFD476")], [0.26, 0.83, 0.16, Color("#6AEEDD")],
	[0.58, 0.26, 0.11, Color("#FF9970")], [0.84, 0.73, 0.12, Color("#FFE296")],
	[1.5, 0.12, 0.17, Color("#78D6FF")], [1.74, 0.88, 0.19, Color("#FFAB7E")],
	[2.28, 0.22, 0.16, Color("#FFDF7B")], [2.38, 0.78, 0.16, Color("#FFD373")]
]
var time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	time += delta
	if time > 4.0:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var radius := minf(size.x * 0.096, size.y * 0.123)
	for burst in BURSTS:
		var age := time - float(burst[0])
		if age < 0.0 or age > 1.52:
			continue
		var center := size * Vector2(burst[1], burst[2])
		var tint: Color = burst[3]
		if age < 0.31:
			var rise := 1.0 - age / 0.31
			var tip := center + Vector2(0, radius * 1.7 * rise * rise)
			draw_line(tip, tip + Vector2.DOWN * radius * 0.28, Color(tint, 0.5), 2.5, true)
			draw_circle(tip, radius * 0.03, Color.WHITE)
			continue
		var t := (age - 0.31) / 1.21
		var fade := 1.0 - smoothstep(0.37, 1.0, t)
		for i in 30:
			var angle := TAU * i / 30.0 + float(burst[0]) * 0.75
			var axis := Vector2(cos(angle), sin(angle)) * radius * (0.64 if i % 2 == 0 else 1.0)
			var start := maxf(0.0, t - 0.056)
			var tip := center + axis * t * (2.0 - t) + Vector2.DOWN * radius * 0.55 * t * t
			var tail := center + axis * start * (2.0 - start) + Vector2.DOWN * radius * 0.55 * start * start
			draw_line(tail, tip, Color(tint, 0.72 * fade), 2.0, true)
			draw_circle(tip, radius * 0.045, Color(tint, 0.18 * fade))
			draw_circle(tip, radius * (0.016 + 0.007 * sin(i + t * 17.0)), Color(tint.lerp(Color.WHITE, 0.46), fade))
