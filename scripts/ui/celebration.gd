extends Control
# Short vector ornaments. Shared by event ribbons, cards and the F6 studio.
const City = preload("res://scripts/core/city_events.gd")
const SOUNDS := ["ph_tet","ph_boom","ph_crisis","ph_rain","ph_works","ph_market","ph_market","ph_tet","ph_works","ph_tet","ph_crisis","ph_market","ph_tet","ph_market","ph_tet","ph_boom","ph_market"]
const DOUBLE := 17
const CHANCE := 18
const FORTUNE := 19
const GOLD := Color("ffdc8b")
var motif := -1
var progress := 1.0
var tint := GOLD

func burst(parent: Control, kind: int) -> void:
	if not bool(Engine.get_meta("ctp_night_fx",true)):
		queue_free()
		return
	name = "Ornaments"
	mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	motif = kind
	tint = Color(City.EVENTS[kind][2]) if kind<DOUBLE else [GOLD,Color("ffb5a4"),Color("96ddc7")][kind-DOUBLE]
	progress = 0.0

func _process(delta: float) -> void:
	progress += delta/(1.65 if motif<DOUBLE else 0.72)
	if progress>=1.0 or not bool(Engine.get_meta("ctp_night_fx",true)) or not is_visible_in_tree():
		queue_free()
	else:
		queue_redraw()

func star(p: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(p+Vector2.UP.rotated(i*PI/4.0)*r*(1.0 if i%2==0 else 0.31))
	draw_colored_polygon(pts,c)

func _draw() -> void:
	var t := progress
	if t<=0 or t>=1: return
	var ease := 1.0-pow(1.0-t,3)
	var opacity := smoothstep(0.0,0.08,t)*(1.0-smoothstep(0.49,1.0,t))
	var ink := Color(tint,opacity)
	var gold := Color(GOLD,opacity)
	var c := size*0.5
	if motif==DOUBLE:
		for side: int in [-1,1]:
			var mid := Vector2(216+side*80,134)
			for i in 9:
				var dir := Vector2.UP.rotated(side*(i-2)*0.42)
				star(mid+dir*(64+ease*(26+i%3*9)),(3+i%3)*opacity,gold)
			draw_arc(mid,59+ease*25,-PI*.92,-.24,36,ink,2.1,true)
		return
	if motif==CHANCE or motif==FORTUNE:
		var r := minf(c.x-12,c.y-8)
		if r<10: return
		for side: int in [-1,1]:
			var ang := TAU*t+side*PI*0.5
			draw_arc(c,r-4,ang-1.1,ang,32,gold,2.7,true)
			for i in 5:
				var run := fposmod(t*1.5-i*.13,1.0)
				var span := maxf(0,c.x-r-35)
				var d := run if motif==CHANCE else 1.0-run
				star(c+Vector2(side*(r+16+span*d),sin(run*TAU)*17),5*sin(run*PI)+0.1,ink)
		return
	# The quiet central area keeps event text and turn counts legible.
	for side: int in [-1,1]:
		for i in 8:
			var u := clampf(t*1.45-i*0.057,0.0,1.0)
			var k := sin(PI*u)
			if k<0.01: continue
			var p := c+Vector2(side*(c.x+14+((i*31)%64)*k),32-((i*47)%59)-48*u)
			var r := (5.0+i%3)*k
			var col := Color(tint,opacity*k)
			match motif:
				City.TET:
					for j in 5:
						draw_circle(p+Vector2.UP.rotated(TAU*j/5+side*u*3)*r*.75,r*.56,col,true,-1,true)
					draw_circle(p,r*.41,gold)
				City.TOUR,City.SHARE:
					var dy := 1 if motif==City.TOUR else -1
					p.y = c.y+dy*(45-106*u)
					draw_polyline(PackedVector2Array([p+Vector2(-r,dy*r),p,p+Vector2(r,dy*r)]),col,2.6,true)
				City.GALE:
					p.y = c.y-72+135*u
					draw_line(p,p+Vector2(-4,14)*k,col,2.1,true)
					if u>.6: draw_arc(p+Vector2(-4,14),1+10*(u-.6),.12,PI-.12,14,ink,1.4,true)
				City.BUILD:
					var w := Vector2(2.4*r,1.15*r)
					draw_rect(Rect2(p-w*.5,w),col)
					draw_line(p-w*.46,p+Vector2(w.x,-w.y)*.46,gold,1.4,true)
				City.SHOP:
					if i%2==0: star(p,r,gold)
					else:
						draw_rect(Rect2(p-Vector2(r,.5*r),Vector2(2*r,1.6*r)),col)
						draw_arc(p-Vector2(0,.44*r),r*.55,PI,TAU,16,gold,1.5,true)

				_:
					star(p,r,col if i%2 else gold)
