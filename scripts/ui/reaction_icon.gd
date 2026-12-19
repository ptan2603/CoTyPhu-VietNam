extends Control
# Vector stickers with a 64 x 64 design grid. No platform emoji fonts required.
const INK := Color("#432338")
const RED := Color("#ef3e65")
const LIGHT := Color("#fff2bb")
const POP := Color("#ffcb60")
const AQUA := Color("#74e8e8")
var face := 0

func _init(index := 0) -> void:
	face = index
	mouse_filter = MOUSE_FILTER_IGNORE

func _dot(x:float,y:float,r:float,c:Color) -> void:
	draw_circle(Vector2(x,y),r,c,true,-1,true)

func _stroke(a:Vector2,b:Vector2,w:float,c:Color=INK) -> void:
	draw_line(a,b,c,w,true)
	draw_circle(a,w*0.5,c,true,-1,true)
	draw_circle(b,w*0.5,c,true,-1,true)

func _curve(x:float,y:float,r:float,a:float,b:float,w:float,c:Color=INK) -> void:
	draw_arc(Vector2(x,y),r,a*PI,b*PI,22,c,w,true)

func _heart(x:float,y:float,r:float) -> void:
	_dot(x-r*0.45,y-r*0.24,r*0.59,RED)
	_dot(x+r*0.45,y-r*0.24,r*0.59,RED)
	draw_colored_polygon(PackedVector2Array([Vector2(x-r,y-r*0.05),Vector2(x+r,y-r*0.05),Vector2(x,y+r)]),RED)
	_dot(x-r*0.56,y-r*0.47,r*0.18,Color.WHITE)

func _star(x:float,y:float,r:float,c:Color) -> void:
	var pts:=PackedVector2Array()
	for i in 10:
		pts.append(Vector2(x,y)+Vector2.UP.rotated(TAU*i/10.0)*r*(1.0 if i%2==0 else 0.53))
	draw_colored_polygon(pts,c)

func _hand(x:float,y:float,s:float) -> void:
	for edge in [true,false]:
		var c := INK if edge else LIGHT
		var width := 3.0 if edge else 0.0
		_dot(x,y,6.3+width*0.5,c)
		for i in 3:
			var p := Vector2(x+s*(i-1)*3.6,y)
			_stroke(p,p+Vector2(s*(i*1.6-3),-10+abs(i-1)*2),3.8+width,c)
		_stroke(Vector2(x,y+2),Vector2(x-8*s,y-5),4.1+width,c)

func _draw() -> void:
	draw_set_transform(size*0.5-Vector2.ONE*minf(size.x,size.y)*0.5,0,Vector2.ONE*minf(size.x,size.y)/64.0)
	_dot(32,34,27,Color("#06141e"))
	_dot(32,32,27,LIGHT)
	_dot(32,32,25.6,Color("#e77824"))
	_dot(32,30,24,POP)
	_dot(32,27,20,Color("#ffdc69"))
	_curve(32,31,21,1.21,1.58,2.6,LIGHT)
	_dot(15,36,4.2,Color("#ff9873"))
	_dot(49,36,4.2,Color("#ff9873"))
	for side in [-1,1]:
		var x:float=32+side*10
		if face==5: _heart(x,28,7.8)
		elif face==7: _star(x,28,8.3,INK)
		elif face in [1,2,6] or (face==4 and side==1):
			if face==2:
				_stroke(Vector2(x+side*4,24),Vector2(x-side*3,29),3.6)
				_stroke(Vector2(x-side*3,29),Vector2(x+side*4,31),3.6)
			else: _curve(x,30,5,1.05,1.95,3.4)
		else:
			_dot(x,28,5.2 if face==3 else 3.8,INK)
			_dot(x-1,26.7,1.35,Color.WHITE)
	match face:
		3:
			_dot(32,42,6.5,INK)
			_dot(32,45,2.8,RED)
			_stroke(Vector2(53,17),Vector2(57,5),4,LIGHT)
			_dot(52,22,2,LIGHT)
		0,6:
			_curve(32,33,10,0.1,0.9,3.5)
			if face==0:
				_hand(52,49,1)
				_curve(49,47,15,-0.34,-0.06,2.4,LIGHT)
			else:
				_stroke(Vector2(49,14),Vector2(51,20),5,AQUA)
				_dot(51,21,5,AQUA)
				_dot(52,20,1.6,Color.WHITE)
		_:
			var lip:=PackedVector2Array()
			for i in 25: lip.append(Vector2(32,36)+Vector2.RIGHT.rotated(PI*i/24)*12)
			draw_colored_polygon(lip,INK)
			_stroke(Vector2(29,44),Vector2(35,44),4.6,RED)
			if face==4: _stroke(Vector2(35,43),Vector2(38,49),7,RED)
			if face==1:
				_hand(19,53,-1)
				_hand(45,53,1)
			if face==2:
				for s in [-1,1]: _stroke(Vector2(32+s*19,32),Vector2(32+s*24,41),6,AQUA)
	if face in [1,5,7]:
		_star(8,11,6,LIGHT)
		_star(56,16,4,LIGHT)
