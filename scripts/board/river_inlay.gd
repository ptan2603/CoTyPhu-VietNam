extends "res://scripts/board/inlay_mesh.gd"

const BRASS := Color("#D9A255")
const HONEY := Color("#FFD58D")
const JADE := Color("#327477")

func surround(parent: Node3D,half: float) -> void:
	var size := half*2.0
	# Three stepped rails just outside the collision boxes.
	join(ring(size+0.34,size+0.34,0.25,0.042),ring(size+0.40,size+0.40,0.28,-0.016),Color("#B48148"))
	frame(size+0.34,size+0.34,0.25,0.042,0.17,Color("#193742"))
	frame(size+0.31,size+0.31,0.24,0.045,0.034,HONEY)
	frame(size+0.10,size+0.10,0.16,0.046,0.018,BRASS)
	join(ring(size+0.42,size+0.42,0.24,-0.155),ring(size+0.42,size+0.42,0.24,-0.194),BRASS)
	mount(parent,"LacquerRails",0.65)

func basin(parent: Node3D,inner: float,city:=0) -> void:
	const Atlas=preload("res://scripts/board/destinations.gd")
	var base:=Color(Atlas.WATER[city])
	var glow:=Color(Atlas.SHINE[city])
	var n := 28
	var span := inner-0.04
	# Bake the pool's soft gradient into a single vertex grid.
	for i in n:
		for j in n:
			for k in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var p: Vector2 = (Vector2(i,j)+k)/float(n)-Vector2.ONE*0.5
				var a := clampf(1.0-maxf(absf(p.x),absf(p.y))*2,0.0,1.0)
				var b := clampf(1.0-(p-Vector2(0.12,-0.12)).length()*2.3,0.0,1.0)
				vertices.append(Vector3(p.x*span,0.041,p.y*span))
				colors.append(Color("#081F30").lerp(base,minf(1.0,a*2.8)).lerp(glow,b*0.56))
	var w := inner-0.42
	frame(w,w,0.22,0.047,0.034,BRASS)
	frame(w-0.16,w-0.16,0.21,0.048,0.016,Color("#AE8753"))
	for side in 4:
		var u := Vector3.RIGHT.rotated(Vector3.UP,PI*0.5*side)
		var v := Vector3.BACK.rotated(Vector3.UP,PI*0.5*side)
		var origin := (u+v)*(w*0.5-0.10)+Vector3.UP*0.052
		for dir in 2:
			var dx := u if dir == 0 else v
			var dz := v if dir == 0 else u
			var last := origin-dx*1.17
			for q in [Vector2(1.17,0.12),Vector2(0.65,0.12),Vector2(0.65,0.28),Vector2(0.45,0.28),Vector2(0.45,0.12),Vector2(0.30,0.12),Vector2(0.30,0.30)]:
				var nxt: Vector3 = origin-dx*q.x-dz*q.y
				stroke(last,nxt,0.026,BRASS)
				last = nxt
		var mid := v*(w*0.5-0.105)+Vector3.UP*0.051
		for sign_value in [-1,1]:
			var p: Vector3 = mid+u*sign_value*0.40
			stroke(p,mid+v*0.095,0.031,HONEY)
			stroke(p,mid-v*0.17,0.031,HONEY)
		ellipse(mid-v*0.045,0.053,0.053,HONEY,12)
	# A repeating fan pattern fades into the dark edges of the pool.
	for a in 4:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,a*PI*0.5)
		var out := Vector3.BACK.rotated(Vector3.UP,a*PI*0.5)
		for i in range(-5,6):
			for r in [0.20,0.30]:
				var start := dir*i*0.613 + out*4.365 + Vector3.UP*0.047
				var last: Vector3 = start-dir*r
				for j in range(1,11):
					var t := PI*j/10.0
					var p: Vector3 = start-dir*cos(t)*r-out*sin(t)*r
					stroke(last,p,0.017,Color("#21505A"))
					last = p
	mount(parent,"CenterArea",0.56)

func flourishes(root: Node3D) -> void:
	for side in [-1,1]:
		var c := Vector3(side*2.215,0.064,0.218)
		for y in [-1,1]:
			tri(c+Vector3.RIGHT*0.11,c-Vector3.RIGHT*0.11,c+Vector3.BACK*y*0.121,HONEY)
		band(c+Vector3.RIGHT*side*0.27,0.255,0.028,BRASS)
		band(c-Vector3.RIGHT*side*0.22,0.14,0.028,BRASS)
	for i in 3:
		var center := Vector3(0,0.052,3.57+i*0.195)
		var w := 1.64-i*0.26
		for side in [-1,1]:
			var last := center
			for j in range(1,23):
				var t := j/22.0
				var q := center+Vector3(side*t*w,0,0.095*sin(t*TAU*1.8))
				stroke(last,q,0.025,JADE)
				last = q
	mount(root,"RiverFiligree",0.67)
