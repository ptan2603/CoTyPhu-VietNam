extends Control
# Read-only countdown. The game or host remains authoritative.
var progress := -1.0
var urgent := false
var glow := 0.0
var seconds := -1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(48,48)

func update_time(ms: int,limit: int) -> void:
	visible = ms >= 0
	if not visible: return
	var ratio := snappedf(clampf(float(ms)/limit,0,1),0.005)
	var sec := ceili(ms/1000.0)
	if ratio == progress and seconds == sec: return
	seconds = sec
	progress = ratio
	urgent = ms <= 3000
	glow = (0.5+0.5*cos(ms*TAU/1000.0)) if urgent and bool(Engine.get_meta("ctp_night_fx",true)) else 0.0
	queue_redraw()

func _draw() -> void:
	var tint := Color("#FFE79C") if not urgent else Color("#FF966B")
	draw_circle(Vector2(24,24),22+glow*2,Color("#162533"),true,-1,true)
	draw_arc(Vector2(24,24),18,0,TAU,48,Color("#44535A"),3,true)
	if progress > 0:
		draw_arc(Vector2(24,24),18,-PI/2,-PI/2+TAU*progress,48,tint,3+glow,true)
	draw_string(ThemeDB.fallback_font,Vector2(0,31),str(seconds),HORIZONTAL_ALIGNMENT_CENTER,48,19,Color.WHITE)
