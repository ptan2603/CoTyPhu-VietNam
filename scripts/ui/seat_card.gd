extends Control
const Rules = preload("res://scripts/core/match_rules.gd")
# Persistent HUD seat. No gameplay state, and no input over the board.
const UI = preload("res://scripts/ui/ui_theme.gd")
const Cast = preload("res://scripts/pho_hoi/catalog.gd")
const EXTENT := Vector2(344,134)
const PORTRAIT := Vector2(52,54)
var name_tag: Label
var balance: Label
var count: Label
var state: Label
var ping: Label
var delta_tag: Label
var number: Label
var face: Texture2D
var accent := Color.WHITE
var box: StyleBoxFlat
var pulse: Tween
var highlight := false
var phase := 0.0
var orbit := Node2D.new()

func _line(x: int,y: int,w: int,h: int,px: int,tint: Color,align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	add_child(l)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.position = Vector2(x,y)
	l.size = Vector2(w,h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	return l

func _ready() -> void:
	add_to_group("ctp_ambient")
	size = EXTENT
	mouse_filter = MOUSE_FILTER_IGNORE
	orbit.position = PORTRAIT
	orbit.draw.connect(_draw_orbit)
	orbit.hide()
	add_child(orbit)
	name_tag = _line(107,6,220,36,24,UI.NIGHT_TEXT)
	balance = _line(106,42,218,47,32,UI.GOLD)
	count = _line(37,94,111,32,20,UI.NIGHT_TEXT)
	number = _line(66,66,28,28,18,UI.NIGHT_INK,HORIZONTAL_ALIGNMENT_CENTER)
	state = _line(146,94,182,32,20,UI.NIGHT_MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	ping = _line(236,10,92,27,17,UI.NIGHT_MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	delta_tag = _line(218,49,110,33,21,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	delta_tag.hide()
	set_process(false)

func present(data: PlayerData,active: bool,online: bool) -> void:
	accent = data.player_color
	face = Cast.FACES[clampi(data.character_id,0,Cast.FACES.size()-1)]
	highlight = active and not data.is_bankrupt
	modulate = Color("bbbfcc") if data.is_bankrupt else Color.WHITE
	box = UI.night_panel(Color("#11383EFA") if highlight else Color("#101F2AF5"),20,UI.GOLD if highlight else accent.darkened(0.35),0)
	box.set_border_width_all(3 if highlight else 2)
	box.shadow_size = 6
	box.shadow_color = Color(0,0,0,0.28)
	ping.visible = online
	name_tag.size.x = 130 if online else 220
	name_tag.text = ("[%s] "%Rules.team(data.player_id) if Rules.mode==Rules.Mode.TEAMS else "") + data.player_name
	number.text = str(data.player_id+1)
	balance.text = "$%d" % data.money
	_fit_balance()
	count.text = "%d tài sản" % data.get_property_count()
	state.text = "Đang lượt" if highlight else "Chờ lượt"
	if data.is_in_jail:
		state.text = "Đang lượt · Tù" if highlight else "Trong tù"
	if data.is_bankrupt:
		state.text = "Phá sản"
	state.add_theme_color_override("font_color",UI.NIGHT_DANGER if data.is_bankrupt or data.is_in_jail else (UI.NIGHT_MINT if highlight else UI.NIGHT_MUTED))
	apply_detail()

func apply_detail() -> void:
	orbit.visible = highlight
	set_process(highlight and bool(Engine.get_meta("ctp_night_fx",true)))
	queue_redraw()

func _fit_balance() -> void:
	var width := 113 if delta_tag.visible else 220
	var font := balance.get_theme_font("font")
	var px := 32
	while px > 16 and font.get_string_size(balance.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
		px -= 1
	balance.add_theme_font_size_override("font_size",px)
	balance.size.x = width

func flash(amount: int) -> void:
	if pulse and pulse.is_valid(): pulse.kill()
	delta_tag.text = ("+$" if amount>0 else "−$") + str(absi(amount))
	delta_tag.add_theme_color_override("font_color",Color("#84F7C1") if amount>0 else Color("#FFABA3"))
	delta_tag.position.y = 50
	delta_tag.modulate.a = 1
	delta_tag.show()
	_fit_balance()
	pulse = create_tween()
	if bool(Engine.get_meta("ctp_night_fx",true)):
		pulse.tween_property(delta_tag,"position:y",41.0,0.28).set_trans(Tween.TRANS_SINE)
	pulse.tween_interval(1.0)
	pulse.tween_property(delta_tag,"modulate:a",0.0,0.2)
	pulse.tween_callback(_clear_flash)

func _clear_flash() -> void:
	delta_tag.hide()
	_fit_balance()

func _process(delta: float) -> void:
	phase = fmod(phase+delta*1.9,TAU)
	orbit.rotation = phase

# Rotate a cached arc. The portrait and its card only redraw on data changes.
func _draw_orbit() -> void:
	orbit.draw_arc(Vector2.ZERO,44,0,1.25,26,UI.GOLD,3,true)
	orbit.draw_circle(Vector2.from_angle(1.25)*44,3.5,Color.WHITE,true,-1,true)

func _draw() -> void:
	if not box: return
	draw_style_box(box,Rect2(Vector2.ZERO,size))
	draw_circle(PORTRAIT,39,Color("#081724"),true,-1,true)
	draw_arc(PORTRAIT,40,0,TAU,60,accent,4,true)
	draw_texture_rect(face,Rect2(17,19,70,70),false)
	draw_circle(Vector2(80,80),15,UI.NIGHT_BG,true,-1,true)
	draw_circle(Vector2(80,80),13,accent.lightened(0.45),true,-1,true)
	draw_line(Vector2(108,90),Vector2(326,90),Color(1,1,1,0.13),1.5)
	draw_polyline(PackedVector2Array([Vector2(14,110),Vector2(23,102),Vector2(32,110)]),accent,3,true)
	draw_rect(Rect2(17,110,12,8),accent)
	draw_rect(Rect2(21,113,4,5),UI.NIGHT_BG)
