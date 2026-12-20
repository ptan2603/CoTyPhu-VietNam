extends Control

const City=preload("res://scripts/core/city_events.gd")
const UI=preload("res://scripts/ui/ui_theme.gd")
var game:Node
var hud:Control
var shown:=-1
var left:=0
var perks:=""
var tick:=0.0
var elapsed:=0.0
var backing:StyleBoxFlat
var accent:=Color.WHITE
var badge:=Node2D.new()
var last_seat:=-1
var last_perks:={}
var last_loan:=-1
var last_motion:=false
var reader:Control

func _ready() -> void:
	badge.draw.connect(_draw_badge)
	add_child(badge)
	badge.hide()

func attach(parent:Control,source:Node) -> void:
	name="CityRibbon"
	game=source
	hud=parent
	parent.add_child(self)
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(480,88)
	pivot_offset=size/2
	hide()

func _process(delta:float) -> void:
	if not is_instance_valid(game): return
	var seat:int=game.player_manager.active_player_index
	if not is_instance_valid(reader): reader=hud.get_node_or_null("TileReader")
	var blocked:bool=not hud.top_bar.visible or hud.showing_dice or (reader!=null and reader.visible) or game.gameplay_feedback.feed.history.visible or game.property_manager.debt_player_id>=0
	visible=not blocked and (City.kind>=0 or City.perks.has(seat) or City.loans.has(seat))
	if blocked: return
	if not visible and shown<0 and perks.is_empty(): return
	tick+=delta
	if tick<0.04 and shown==City.kind and left==City.remaining(): return
	elapsed+=tick
	tick=0
	var changed:=shown!=City.kind or left!=City.remaining()
	var held:Dictionary=City.perks.get(seat,{})
	var loan:=int(City.loans.get(seat,-1))
	if last_seat!=seat or last_perks!=held or last_loan!=loan:
		last_loan=loan
		last_seat=seat
		last_perks=held.duplicate()
		var names:=PackedStringArray()
		for key in City.BENEFITS:
			if held.has(key): names.append(City.BENEFITS[key])
		if loan>=0: names.append("Còn nợ $%d"%loan)
		if not names.is_empty(): names[0]="Ghế %d  ·  "%(seat+1)+names[0]
		perks="   •   ".join(names)
		changed=true
	left=City.remaining()
	if shown!=City.kind:
		shown=City.kind
		elapsed=0
		if shown>=0:
			game.gameplay_feedback.feed.record("%s · %s"%[City.EVENTS[shown][0],City.EVENTS[shown][1]],Color(City.EVENTS[shown][2]),0)
		else:
			game.gameplay_feedback.feed.record("Sự kiện kết thúc · Hội chợ vẫn còn" if not City.fairs.is_empty() else "Sự kiện kết thúc",UI.NIGHT_MUTED,0)
	if shown<0 and perks.is_empty():
		hide()
		return
	if changed or backing==null:
		accent=Color(City.EVENTS[shown][2]) if shown>=0 else Color("#ffda81")
		backing=UI.night_panel(Color("#0e2230fa"),19,Color(accent,0.72),0)
	var view:=get_viewport_rect().size
	var k:=minf(view.y/855.0,view.x/1430.0)
	var motion:=bool(Engine.get_meta("ctp_night_fx",true))
	if motion and elapsed<0.4:
		k*=1.0-0.09*pow(1.0-elapsed/0.4,3)
	scale=Vector2.ONE*k
	position=Vector2(view.x*0.5,view.y*0.435)-pivot_offset
	if changed: queue_redraw()
	update_badge(motion,changed)

func update_badge(motion:bool,changed:bool) -> void:
	badge.visible=shown>=0
	if badge.visible:
		var t:=elapsed if motion else 0.0
		badge.position=Vector2(45,44+1.65*sin(t*2.4))
		if shown==City.BUILD:
			badge.position.y=44
			badge.rotation=-0.69+0.13*sin(t*4)
		else:
			badge.rotation=0.0
		if changed or motion!=last_motion or (motion and shown in [City.TET,City.GALE]):
			badge.queue_redraw()
	last_motion=motion

func line_text(msg:String,x:float,y:float,w:float,px:int,ink:Color,center:=false) -> void:
	var font:=get_theme_default_font()
	while px>12 and font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w: px-=1
	draw_string(font,Vector2(x,y),msg,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,ink)

func _draw() -> void:
	if backing==null: return
	if shown>=0:
		draw_style_box(backing,Rect2(Vector2.ZERO,size))
		draw_circle(Vector2(45,44),31,Color(accent,0.10),true,-1,true)
		draw_arc(Vector2(45,44),30,0.1,TAU,52,Color(accent,0.5),1.5,true)
		line_text(City.EVENTS[shown][0],89,36,292,24,accent)
		line_text(City.EVENTS[shown][1],89,66,370,20,Color("#f0f5f4"))
		line_text("%d vòng"%left,386,32,80,18,accent,true)
		for i in 2:
			draw_line(Vector2(393+i*36,42),Vector2(422+i*36,42),Color(accent,1.0 if i<left else 0.2),4,true)
	if not perks.is_empty():
		var y:=95 if shown>=0 else 24
		draw_style_box(backing,Rect2(0,y,480,40))
		line_text(perks,12,y+27,456,18,Color("#ffe2a5"),true)

func _draw_badge() -> void:
	var t:=elapsed if bool(Engine.get_meta("ctp_night_fx",true)) else 0.0
	var a:=accent
	var dark:=Color("#132c3d")
	match shown:
		City.TET:
			for i in 5:
				badge.draw_circle(Vector2.UP.rotated(TAU*i/5+0.07*sin(t))*11,8,a,true,-1,true)
			badge.draw_circle(Vector2.ZERO,6,dark)
			badge.draw_circle(Vector2.ZERO,4,UI.GOLD)
		City.TOUR,City.SHARE:
			var sign_y:=1 if shown==City.TOUR else -1
			for i in 3:
				badge.draw_rect(Rect2(-16+i*12,16-(8+i*5 if sign_y>0 else 18-i*5),7,8+i*5 if sign_y>0 else 18-i*5),Color(a,0.5))
			badge.draw_polyline(PackedVector2Array([Vector2(-18,-7+sign_y*8),Vector2(-6,-10),Vector2(3,-6),Vector2(16,-7-sign_y*10)]),a,3,true)
			badge.draw_polyline(PackedVector2Array([Vector2(7,-7-sign_y*10),Vector2(16,-7-sign_y*10),Vector2(16,-7-sign_y)]),a,3,true)
		City.GALE:
			for p in [Vector2(-11,-4),Vector2(0,-10),Vector2(11,-4)]: badge.draw_circle(p,9,a,true,-1,true)
			for i in 3:
				var p:=Vector2(i*10-9,7+fmod(t*12+i*3,8))
				badge.draw_line(p,p+Vector2(-3,6),a,3,true)
		City.BUILD:
			badge.draw_rect(Rect2(-3,-5,6,25),a)
			badge.draw_rect(Rect2(-15,-15,30,11),a)
			badge.draw_rect(Rect2(-13,-13,4,7),dark)
		City.SHOP:
			badge.draw_arc(Vector2(0,-7),8,PI,TAU,25,a,3,true)
			badge.draw_colored_polygon(PackedVector2Array([Vector2(-13,-8),Vector2(13,-8),Vector2(16,16),Vector2(-16,16)]),a)
			badge.draw_line(Vector2(-5,10),Vector2(5,-2),dark,2,true)
			for x in [-5,5]: badge.draw_circle(Vector2(x,4+x),2,dark)

		_:
			var symbols:=["BUS","$","ϟ","×2","%","?","×2,5","$","◇","$","%"]
			badge.draw_arc(Vector2.ZERO,20,0,TAU,48,a,2,true)
			badge.draw_string(get_theme_default_font(),Vector2(-23,7),symbols[shown-6],HORIZONTAL_ALIGNMENT_CENTER,46,17,a)
