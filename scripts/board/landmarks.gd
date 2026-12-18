extends "res://scripts/board/inlay_mesh.gd"
# Models in board units. Front is +Z. One vertex-colour batch per fixed landmark.
const Ink=preload("res://scripts/board/inlay_mesh.gd")
const BEAM:=Color("#833F2D")
const IVORY:=Color("#FFE6AB")
const RED:=Color("#D55335")
const JADE:=Color("#359C83")
const GOLD:=Color("#FFB33E")
const NIGHT:=Color("#152F41")
const AQUA:=Color("#86D1CB")
const BRICK:=Color("#A13B30")
var lights:=Ink.new()

func box(x:float,y:float,z:float,w:float,h:float,d:float,t:Color)->void:
	block(Vector3(x,y,z),Vector3(w,h,d),t)

func rod(a:Vector3,b:Vector3,r:float,t:Color,n:int=6)->void:
	var v:=(b-a).normalized()
	var u:=v.cross(Vector3.BACK if absf(v.z)<0.96 else Vector3.RIGHT).normalized()*r
	var prev:=u
	for k in range(1,n+1):
		var edge:=u.rotated(v,TAU*k/n)
		quad(a+prev,a+edge,b+edge,b+prev,t.darkened(0.24*(1.0-cos(TAU*k/n))*0.5))
		tri(b,b+prev,b+edge,t.lightened(0.13))
		prev=edge

func gem(c:Vector3,w:float,h:float,t:Color,n:int=8)->void:
	var p:=c+Vector3.RIGHT*w
	for k in range(1,n+1):
		var q:=c+Vector3(cos(TAU*k/n)*w,0,sin(TAU*k/n)*w)
		tri(p,q,c+Vector3.UP*h,t.darkened(0.09*(k%3)))
		tri(p,q,c-Vector3.UP*h,t.darkened(0.25))
		p=q

func roof(x:float,y:float,z:float,w:float,h:float,d:float,t:Color,curl:=0.0)->void:
	var a:=[]
	var b:=[]
	for s in [Vector2(-1,1),Vector2(1,1),Vector2(1,-1),Vector2(-1,-1)]:
		a.append(Vector3(x+s.x*w/2,y+curl,z+s.y*d/2))
		b.append(Vector3(x+s.x*w*0.29,y+h,z+s.y*d*0.09))
	for k in 4:
		var j:=(k+1)%4
		var tint:=t.darkened(0.19 if k%2 else 0.0)
		var last:Vector3=a[k]
		var high:Vector3=b[k]
		for i in range(1,9):
			var f:=i/8.0
			var low:Vector3=a[k].lerp(a[j],f)-Vector3.UP*(curl*sin(f*PI))
			var ridge:Vector3=b[k].lerp(b[j],f)
			quad(last,low,ridge,high,tint.lightened(0.07*(i%2)))
			rod(last,low,0.014,IVORY if curl else BEAM,4)
			last=low
			high=ridge
		rod(a[k],b[k],0.013,t.lightened(0.24),5)
	box(x,y+h,z,w*0.62,0.038,d*0.19,t.lightened(0.1))

func arch(x:float,y:float,z:float,w:float,h:float)->void:
	var c:=Vector3(x,y+h-w*0.5,z)
	box(x,(y+c.y)/2,z,w,c.y-y,0.012,NIGHT)
	var p:=c+Vector3.RIGHT*w*0.5
	for i in range(1,11):
		var q:=c+Vector3(cos(i*PI/10),sin(i*PI/10),0)*w*0.5
		tri(c,p,q,NIGHT)
		rod(p,q,0.012,IVORY,4)
		p=q
	lights.band(Vector3(x,0.068,z+0.24),w*0.7,0.026,GOLD)
	lights.block(Vector3(x,y+0.03,z+0.014),Vector3(w*0.54,0.049,0.014),GOLD)

func _market()->void:
	# A clock tower, pitched tile roofs, glazed clerestory and arcades.
	box(0,0.13,-0.08,4.03,0.16,1.09,Color("#AA8762"))
	box(0,0.425,-0.14,3.87,0.47,0.84,Color("#FFCE78"))
	roof(0,0.64,-0.14,4.09,0.37,1.02,RED)
	for side in [-1,1]:
		for j in 5:
			var x:float=side*(0.59+j*0.287)
			arch(x,0.21,0.291,0.177,0.339)
			box(x,0.606,0.299,0.18,0.05,0.023,JADE)
		box(side*1.78,0.49,-0.01,0.34,0.60,0.84,IVORY)
		roof(side*1.78,0.765,-0.01,0.526,0.26,0.95,BRICK)
		arch(side*1.78,0.21,0.421,0.20,0.41)
	box(0,0.79,0.075,0.79,1.20,0.78,Color("#F9C36B"))
	for s in [-1,1]:
		box(s*0.361,0.8,0.48,0.065,1.20,0.046,IVORY)
	arch(0,0.205,0.48,0.43,0.537)
	box(0,0.835,0.48,0.89,0.065,0.11,BEAM)
	box(0,1.357,0.08,0.91,0.077,0.9,IVORY)
	rod(Vector3(0,1.1,0.46),Vector3(0,1.1,0.497),0.211,BEAM,32)
	rod(Vector3(0,1.1,0.50),Vector3(0,1.1,0.51),0.18,IVORY,32)
	var hub:=Vector3(0,1.1,0.522)
	for i in 12:
		var dir:=Vector3.RIGHT.rotated(Vector3.BACK,i*PI/6)
		rod(hub+dir*0.134,hub+dir*0.166,0.009,BEAM,4)
	rod(hub,hub+Vector3(-0.073,0.065,0),0.017,NIGHT)
	rod(hub,hub+Vector3(0.091,0.084,0),0.013,NIGHT)
	roof(0,1.41,0.08,1.02,0.255,1.04,RED)
	rod(Vector3(0,1.65,0.08),Vector3(0,1.92,0.08),0.016,GOLD)
	tri(Vector3(0,1.9,0.08),Vector3(0.26,1.83,0.08),Vector3(0,1.75,0.08),RED)

func _tower()->void:
	ellipse(Vector3(0,0.089,0),1.36,0.79,Color("#84AC64"))
	ellipse(Vector3(0,0.091,0),1.18,0.76,Color("#487962"))
	for i in 3:
		var w:float=[1.56,1.23,0.71][i]
		var z:=w*0.32
		var y:float=[0.108,0.598,1.025][i]
		var h:float=[0.46,0.40,0.318][i]
		box(0,y+h*0.5,0,w,h,z*2,Color("#E4BB8C"))
		box(0,y,0,w+0.09,0.064,2*z+0.09,Color("#896955"))
		box(0,y+h,0,w+0.113,0.073,2*z+0.107,IVORY)
		var n:=3 if i<2 else 1
		for j in n:
			var x:float=(j-(n-1)*0.5)*w*0.301
			arch(x,y+0.039,z+0.009,0.178 if i else 0.221,h*0.75)
			for s in [-1,1]:
				box(x+s*w*0.139,y+h/2,z+0.022,0.029,h,0.046,IVORY)
		for s in [-1,1]:
			box(w*0.5*s,y+h*0.5,0,0.023,h*0.626,w*0.24,NIGHT)
	roof(0,1.41,0,0.98,0.23,0.79,Color("#398876"),0.15)
	gem(Vector3(0,1.76,0),0.076,0.16,GOLD)
	for i in 7:
		band(Vector3(sin(i*0.77)*0.17,0.058,0.86+i*0.071),0.70-i*0.063,0.025,Color("#629A85"))
	# Low red footbridge over the jade lake.
	for i in 18:
		var x:=0.98+i*0.086
		var y:=0.133+0.166*sin(PI*i/17)
		box(x,y,-0.11,0.094,0.046,0.27,RED)
		box(x,y+0.136,0.01,0.098,0.03,0.033,RED)
		if i%3==0:
			box(x,y*0.5+0.09,0.01,0.038,y+0.18,0.043,BRICK)
			gem(Vector3(x,y+0.183,0.01),0.032,0.045,GOLD)

func _dragon()->void:
	box(0,0.40,0,4.86,0.118,0.62,Color("#567986"))
	for j in range(-2,3):
		box(j*1.048,0.228,0,0.163,0.353,0.438,Color("#B6BEB6"))
		box(j*1.048,0.102,0,0.345,0.116,0.571,NIGHT)
		lights.band(Vector3(j*1.048,0.066,0.494),0.171,0.084,GOLD)
	for i in 17: band(Vector3((i-8)*0.284,0.464,0.092),0.152,0.023,IVORY)
	box(0,0.47,0.29,4.86,0.067,0.051,Color("#EE8B2D"))
	for i in 48:
		var a:=_spine(i)
		var b:=_spine(i+1)
		rod(a,b,0.124 if i>5 else 0.023+i*0.017,GOLD,9)
		if i%2==0:
			rod(a+Vector3.UP*0.10,a+Vector3(-0.075,0.224,0),0.028,RED,5)
			if a.y>0.64:rod(a,Vector3(a.x,0.47,a.z),0.016,IVORY,4)
			lights.block(Vector3(a.x,0.416,0.327),Vector3(0.086,0.023,0.022),AQUA)
	var c:=_spine(49)
	box(c.x+0.086,c.y,c.z,0.401,0.289,0.307,GOLD)
	box(c.x+0.31,c.y-0.057,c.z,0.288,0.134,0.262,Color("#FFCC59"))
	box(c.x+0.263,c.y-0.155,c.z,0.361,0.089,0.239,BRICK)
	for s in [-1,1]:
		var eye:=c+Vector3(0.124,0.038,s*0.157)
		gem(eye,0.061,0.061,NIGHT)
		gem(eye+Vector3(0.01,0.02,s*0.035),0.028,0.023,IVORY)
		rod(eye+Vector3(-0.118,0.107,0),eye+Vector3(-0.34,0.354,s*0.016),0.041,GOLD)
		rod(eye+Vector3(0.127,0.047,0),eye+Vector3(-0.19,0.15,0),0.035,RED)
		rod(eye+Vector3(0.159,-0.045,0),eye+Vector3(0.457,-0.119,0),0.017,IVORY)
		for i in 3:
			rod(eye+Vector3(-0.154,0.015-i*0.078,0),eye+Vector3(-0.413,-0.052-i*0.104,0),0.045,RED)

func _spine(i:int)->Vector3:
	var x:=-2.35+i*0.082
	return Vector3(x,0.82+0.237*sin((x+2.12)*4.05)+maxf(0,x-1.21)*0.61,-0.109)

func skiff(t:Color,cargo:bool)->void:
	for i in 12:
		var a:=i/6.0-1
		var b:=(i+1)/6.0-1
		var x1:=Vector3(a*0.79,0.102+a*a*0.124,0)
		var x2:=Vector3(b*0.79,0.102+b*b*0.124,0)
		var w1:=Vector3.BACK*(1-a*a)*0.258
		var w2:=Vector3.BACK*(1-b*b)*0.258
		quad(x1-w1,x1+w1,x2+w2,x2-w2,BEAM)
		for s in [-1,1]:
			quad(x1+w1*s,x2+w2*s,(x2+w2*s)*Vector3(0.9,0.05,0.76),(x1+w1*s)*Vector3(0.9,0.05,0.76),t.darkened(0.25))
			rod(x1+w1*s,x2+w2*s,0.019,IVORY,4)
	for s in [-1,1]:
		for dx in [-0.36,0.008]:
			box(dx,0.27,s*0.163,0.023,0.308,0.024,BEAM)
	roof(-0.191,0.408,0,0.595,0.085,0.463,t)
	if cargo:
		for i in 4:
			for j in 3:
				gem(Vector3(0.099+i*0.086,0.174+0.021*((i+j)%2),(j-1)*0.095),0.072,0.081,[GOLD,RED,JADE][j])
		rod(Vector3(-0.444,0.157,0),Vector3(-0.444,1.096,0),0.014,BEAM,4)
		for i in 3: gem(Vector3(-0.385,0.989-i*0.108,0),0.063,0.074,[RED,GOLD,JADE][i])
	else:
		gem(Vector3(0.188,0.264,0),0.082,0.105,RED)
		gem(Vector3(0.188,0.39,0),0.14,0.079,IVORY)

func _delta()->void:
	for i in 3:
		var x:=(i-1)*0.76
		box(x,0.515,-0.465,0.68,0.424,0.532,[Color("#F8B962"),JADE,Color("#FFDA96")][i])
		for s in [-1,1]:
			box(x+s*0.236,0.248,-0.254,0.048,0.45,0.054,BEAM)
		box(x,0.319,-0.142,0.746,0.096,0.195,BEAM)
		box(x-0.109,0.496,-0.192,0.162,0.342,0.018,NIGHT)
		box(x+0.155,0.558,-0.188,0.164,0.15,0.02,NIGHT)
		roof(x,0.735,-0.471,0.849,0.257,0.78,[RED,Color("#217674"),BRICK][i])
		for k in 7:
			box(x-0.288+k*0.096,0.672,-0.107,0.096,0.072,0.217,IVORY if k%2 else RED)
		lights.block(Vector3(x+0.155,0.557,-0.175),Vector3(0.142,0.117,0.014),GOLD)

func car(t:Color)->void:
	box(0,0.066,0,0.321,0.088,0.145,t)
	box(-0.012,0.132,0,0.181,0.069,0.126,NIGHT)
	box(-0.012,0.17,0,0.166,0.024,0.132,t)
	for s in [-1,1]:
		for k in [-1,1]:rod(Vector3(0.1*s,0.043,0.068*k),Vector3(0.1*s,0.043,0.082*k),0.041,NIGHT)
		box(0.162,0.078,0.044*s,0.013,0.036,0.034,IVORY)

func tree(palm:bool,shade:Color)->void:
	rod(Vector3.ZERO,Vector3(0.053,0.704,0),0.047,BEAM)
	if palm:
		for i in 9:
			var d:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/9)
			var c:=Vector3(0.053,0.696,0)
			var mid:=c+d*0.235+Vector3.UP*(0.192 if i%2 else 0.089)
			var v:=d.cross(Vector3.UP)*0.091
			var edge:=mid+d*0.308-Vector3.UP*0.166
			quad(c,mid+v,edge,mid,shade)
			quad(c,mid-v,edge,mid,shade.lightened(0.2))
	else:
		for i in 5:
			gem(Vector3(sin(i*4.4)*0.148,0.585+i*0.089,cos(i*4.4)*0.145),0.218,0.242,shade.lightened(i*0.06))

func install(parent:Node3D,city:int)->void:
	match city:
		1: _market()
		2: _tower()
		3: _dragon()
		4: _delta()
	if city==1:
		box(0,0.073,0.803,4.65,0.045,0.49,NIGHT)
		for i in 16:band(Vector3((i-7.5)*0.285,0.1,0.807),0.123,0.017,IVORY)
	for side in [-1,1]:
		var x:float=side*[2.03,2.09,1.27,2.38,1.47][city]
		var z:float=0.49 if city in [0,1,3] else 0.14
		rod(Vector3(x,0.053,z),Vector3(x,0.54,z),0.023,BEAM)
		gem(Vector3(x,0.563,z),0.103,0.123,GOLD)
		gem(Vector3(x,0.699,z),0.058,0.067,BEAM)
		lights.ellipse(Vector3(x,0.064,z+0.121),0.128,0.061,GOLD,16)
		lights.block(Vector3(x,0.562,z),Vector3(0.123,0.151,0.125),IVORY)
	if city!=1:
		for j in 25:
			var p:=Vector3(2.33*sin(j*7.2),0.055,0.631+0.529*cos(j*9.71))
			band(p,0.034+0.135*(j%5)/5,0.02,Color("#438884"))
	mount(parent,"Landmark",0.7)
	lights.mount(parent,"Lamps",0.86)
