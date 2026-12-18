extends Control
# A scalable enamel insignia. Every glyph is drawn in a 92-unit square.
var index := 0
var earned := false
var ink: Color
var field: Color

func _init(id: int, open: bool) -> void:
	index=id
	earned=open
	custom_minimum_size=Vector2(88,88)
	size_flags_vertical=SIZE_SHRINK_CENTER
	mouse_filter=MOUSE_FILTER_IGNORE

func polygon(coords: Array, tone: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(0,coords.size(),2): pts.append(Vector2(coords[i],coords[i+1]))
	draw_colored_polygon(pts,tone)

func _draw() -> void:
	ink=Color("ffdc89") if earned else Color("8da9b4")
	field=Color(["155153","3b4467","63373a","275543"][index%4]) if earned else Color("21333d")
	draw_set_transform(size*.5-Vector2(0,5))
	for side: int in [-1,1]:
		polygon([0,20,side*18,14,side*25,41,side*15,37,side*7,44],Color("d96851") if earned else Color("405364"))
	draw_circle(Vector2.ZERO,36,field,true,-1,true)
	draw_arc(Vector2.ZERO,35,0,TAU,60,ink,2.4,true)
	draw_arc(Vector2.ZERO,30,0,TAU,60,Color(ink,.48),1.3,true)
	match index:
		0,7,13:
			polygon([-21,-12,-10,-4,0,-19,10,-4,21,-12,15,9,-15,9],ink)
			draw_line(Vector2(-15,14),Vector2(15,14),ink,3,true)
			if index>0:
				draw_string(ThemeDB.fallback_font,Vector2(-15,6),"3" if index==7 else "10",HORIZONTAL_ALIGNMENT_CENTER,30,14,field)
		1,6,8:
			for i in (1 if index==1 else 3):
				var p:=Vector2(-7+6*i,6-6*i) if index!=1 else Vector2.ZERO
				draw_circle(p,15,field)
				draw_arc(p,15,0,TAU,36,ink,2,true)
				draw_string(ThemeDB.fallback_font,p+Vector2(-11,7),"$",HORIZONTAL_ALIGNMENT_CENTER,22,19,ink)
		2,3,9,11:
			var towers := 1 if index in [2,11] else 3
			for j in towers:
				var x := 0 if towers==1 else (j-1)*13
				var y := -14 if x==0 else -5
				draw_rect(Rect2(x-5,y,10,14-y),ink)
				for h in range(y+3,12,7): draw_rect(Rect2(x-2,h,4,4),field)
			draw_line(Vector2(-20,15),Vector2(20,15),ink,2,true)
			if towers==1:
				if index==2: polygon([-15,-10,0,-21,15,-10],ink)
				else: draw_string(ThemeDB.fallback_font,Vector2(-23,4),"H",HORIZONTAL_ALIGNMENT_LEFT,18,16,ink)
		4:
			draw_rect(Rect2(-16,-16,32,32),ink)
			for p in [Vector2.ZERO,Vector2(-9,-9),Vector2(9,9),Vector2(-9,9),Vector2(9,-9)]:
				draw_circle(p,3,field,true,-1,true)
		5,12:
			draw_circle(Vector2.ZERO,15,ink,true,-1,true)
			for i in [-1,1]:
				draw_line(Vector2(i*10,-16),Vector2(i*10,-20),ink,2)
				draw_arc(Vector2(i*6,0),8,-PI/2 if i>0 else PI/2,PI/2 if i>0 else 3*PI/2,20,field,1.6,true)
			draw_rect(Rect2(-8,-20,16,4),ink)
			draw_line(Vector2(0,15),Vector2(0,23),ink,3,true)
			if index==12: draw_string(ThemeDB.fallback_font,Vector2(-13,5),"×6",HORIZONTAL_ALIGNMENT_CENTER,26,13,field)
		10:
			draw_rect(Rect2(-17,-16,34,29),ink)
			draw_rect(Rect2(-14,-11,28,13),field)
			for i in [-1,1]:
				draw_circle(Vector2(i*11,8),2.7,field)
				draw_rect(Rect2(i*11-3,12,6,6),ink)
		14:
			polygon([0,19,-17,1,-17,-10,-9,-16,0,-9,9,-16,17,-10,17,1],ink)
			draw_polyline(PackedVector2Array([Vector2(-9,0),Vector2(-2,7),Vector2(10,-6)]),field,3,true)
		15:
			polygon([-21,-5,-5,-21,12,-21,19,-14,19,1,1,19],ink)
			draw_circle(Vector2(11,-13),3,field)
			draw_string(ThemeDB.fallback_font,Vector2(-14,5),"%",HORIZONTAL_ALIGNMENT_CENTER,26,16,field)
	if earned:
		for x in [-29,29]:
			var y := -24 if x>0 else 16
			polygon([x,y-8,x+2,y-2,x+7,y,x+2,y+2,x,y+8,x-2,y+2,x-7,y,x-2,y-2],Color("ffedbd"))
