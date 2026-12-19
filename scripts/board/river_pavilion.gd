extends "res://scripts/board/inlay_mesh.gd"
# Hội An miniature. The bridge, lanterns and roofs share one static mesh.
const GOLD := Color("#F8BB61")
const LIGHT := Color("#FFEAB1")
const WOOD := Color("#74372B")
const INK := Color("#352B35")
const CORAL := Color("#DE5833")

func install(root: Node3D) -> void:
	_moon()
	_bridge()
	_roof(0.0,0.98,1.08,0.49,0.52,Color("#D95637"))
	_roof(0.0,0.70,1.41,0.29,0.35,Color("#AE392E"))
	for side in [-1.0,1.0]:
		_roof(1.38*side,0.80,0.81,0.32,0.43,Color("#AC4A31"))
		for i in 3:
			var x: float = side*(0.92+i*0.50)
			_lantern(x,0.635,0.421,CORAL if i != 1 else GOLD)
	# Tiny ripples, broken up into short reflections at the waterline.
	for i in 5:
		var z := 0.58+i*0.105
		band(Vector3(0.05*sin(4.1*i),0.057,z),0.65-i*0.097,0.033,Color("#B78D54").lerp(Color("#175064"),i*0.18))
		for side in [-1.0,1.0]:
			for k in 3:
				band(Vector3(side*(0.92+k*0.5+0.035*sin(2.7*i)),0.057,z),0.21-0.024*i,0.034,Color("#B47342").lerp(Color("#19515D"),i*0.2))
	var art := mount(root,"LanternBridge",0.69)
	art.position.z = -1.56

func _moon() -> void:
	var center := Vector3(0,0.047,-2.18)
	for i in range(12,0,-1):
		var r := 0.64+0.036*i
		ellipse(center+Vector3.UP*(12-i)*0.00025,r,r*1.785,Color("#815C3A").lerp(Color("#164352"),sqrt(i/12.0)),60)
	ellipse(center+Vector3.UP*0.004,0.63,1.124,GOLD,64)
	ellipse(center+Vector3.UP*0.005,0.596,1.064,Color("#FFF0BB"),64)
	for side in [-1.0,1.0]:
		for i in 3:
			var x: float = side*(0.99+i*0.25)
			var z: float = -2.25+0.16*i+0.24*side
			plume(Vector3(x,0.055,z),0.92-i*0.17,Color("#CE9B59") if i == 0 else Color("#50807B"))
		for p in [Vector2(0.94,-3.05),Vector2(1.56,-2.54),Vector2(2.14,-1.93),Vector2(1.91,-1.34)]:
			var q := Vector3(p.x*side,0.055,p.y)
			var a := Vector3.RIGHT*0.068
			var b := Vector3.BACK*0.151
			quad(q-a,q-b*0.19,q+a,q+b*0.19,LIGHT)
			quad(q-a*0.23,q-b,q+a*0.23,q+b,LIGHT)

func plume(p: Vector3,w: float,tone: Color) -> void:
	band(p,w,0.029,tone)
	ellipse(p+Vector3.RIGHT*(w*0.5),0.033,0.057,tone,12)
	ellipse(p-Vector3.RIGHT*(w*0.5),0.033,0.057,tone,12)

func _bridge() -> void:
	for side in [-1.0,1.0]:
		block(Vector3(1.37*side,0.185,0),Vector3(1.53,0.15,0.74),INK)
		block(Vector3(1.37*side,0.275,0),Vector3(1.56,0.045,0.80),GOLD)
		block(Vector3(1.37*side,0.54,-0.19),Vector3(1.44,0.49,0.11),Color("#743528"))
		for i in 4:
			var x: float = (0.70+0.455*i)*side
			block(Vector3(x,0.44,0.30),Vector3(0.065,0.69,0.09),Color("#D37942"))
			block(Vector3(x,0.13,0.30),Vector3(0.102,0.16,0.115),Color("#735451"))
		block(Vector3(1.38*side,0.403,0.365),Vector3(1.49,0.051,0.06),Color("#FFAF57"))
		for i in 9:
			block(Vector3(side*(0.73+i*0.159),0.338,0.362),Vector3(0.028,0.098,0.046),Color("#B55230"))
		block(Vector3(side*0.504,0.59,0),Vector3(0.372,1.04,0.77),Color("#D7813E"))
		block(Vector3(side*0.697,0.60,0.405),Vector3(0.081,1.05,0.104),WOOD)
		block(Vector3(side*0.497,0.712,0.396),Vector3(0.224,0.325,0.04),WOOD)
		block(Vector3(side*0.497,0.717,0.427),Vector3(0.176,0.272,0.018),LIGHT)
		for i in [-1,1]:
			block(Vector3(side*0.497+i*0.034,0.717,0.44),Vector3(0.014,0.278,0.009),WOOD)
		block(Vector3(side*0.50,0.168,0.392),Vector3(0.38,0.19,0.024),Color("#AA5131"))
	# Semicircular opening, recessed shadow and gold stonework.
	for i in 18:
		var a := PI*i/18.0
		var b := PI*(i+1)/18.0
		var v := Vector3(cos(a),sin(a),0)
		var u := Vector3(cos(b),sin(b),0)
		var p := Vector3(0,0.38,0.387)
		quad(p+v*0.32,p+u*0.32,Vector3(u.x*0.32,1.11,p.z),Vector3(v.x*0.32,1.11,p.z),Color("#D7813E"))
		quad(p+v*0.32,p+u*0.32,p+u*0.32-Vector3.BACK*0.56,p+v*0.32-Vector3.BACK*0.56,INK)
		p.z = 0.398
		quad(p+v*0.315,p+u*0.315,p+u*0.36,p+v*0.36,GOLD)
	block(Vector3(0,0.89,0.438),Vector3(0.49,0.153,0.064),INK)
	for k in [-1,0,1]:
		block(Vector3(k*0.12,0.89,0.475),Vector3(0.046,0.063,0.01),LIGHT)

func _roof(x: float,w: float,y: float,h: float,d: float,tint: Color) -> void:
	# Slightly upturned eaves, stepped courses and individual ceramic ribs.
	for i in 24:
		var a := i/12.0-1.0
		var b := (i+1)/12.0-1.0
		for side in [-1.0,1.0]:
			for j in 4:
				var r := j*0.25
				var t := r+0.25
				var p := _ridge(x,w,y,h,d,a,r,side)
				var q := _ridge(x,w,y,h,d,b,r,side)
				var u := _ridge(x,w,y,h,d,b,t,side)
				var v := _ridge(x,w,y,h,d,a,t,side)
				var col := tint.lightened(0.14 if i%2==0 else 0.0).darkened(j*0.065)
				quad(p,q,u,v,col)
				if j == 3:
					quad(v,u,u-Vector3.UP*0.051,v-Vector3.UP*0.051,WOOD)
				if j in [0,3]:
					quad(u+Vector3.UP*0.008,v+Vector3.UP*0.008,v.lerp(p,0.17)+Vector3.UP*0.008,u.lerp(q,0.17)+Vector3.UP*0.008,GOLD)
				if i == 0 or i == 23:
					var l := p if i==0 else q
					var m := v if i==0 else u
					quad(l,m,m+Vector3.UP*0.037,l+Vector3.UP*0.037,GOLD)
	block(Vector3(x,y+h+0.018,0),Vector3(w*1.21,0.043,0.063),GOLD)

func _ridge(x: float,w: float,y: float,h: float,d: float,k: float,t: float,side: float) -> Vector3:
	return Vector3(x+k*w*(0.57+0.43*t),y+h*(pow(1.0-t,1.65)+0.39*pow(absf(k),5)),d*t*side)

func _lantern(x: float,y: float,z: float,paint: Color) -> void:
	var c := Vector3(x,y,z)
	block(c+Vector3.UP*0.148,Vector3(0.015,0.145,0.018),GOLD)
	block(c-Vector3.UP*0.136,Vector3(0.023,0.10,0.023),GOLD)
	for i in 10:
		var a := TAU*i/10.0
		var b := TAU*(i+1)/10.0
		var u := Vector3(cos(a),0,sin(a))*0.105
		var v := Vector3(cos(b),0,sin(b))*0.105
		for j in [-1,1]:
			var end: Vector3 = c+Vector3.UP*0.112*j
			quad(c+u,c+v,end+v*0.6,end+u*0.6,paint.lerp(LIGHT,0.45 if i%2==1 else 0.11))
			tri(end,end+v*0.6,end+u*0.6,GOLD)
