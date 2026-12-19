extends Control
# Distant silhouettes, drawn only when the time of day changes or the viewport resizes.
const Atlas=preload("res://scripts/board/destinations.gd")
var city:int
var dusk:float
var gradient:=Gradient.new()
var strip:=GradientTexture2D.new()
func _ready()->void:
	strip.gradient=gradient
	strip.fill_from=Vector2.ZERO
	strip.fill_to=Vector2.DOWN
	strip.width=8
	strip.height=512
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _draw()->void:
	if city==0 and dusk>=1.0: return
	draw_set_transform(Vector2.ZERO,0,size/Vector2(1600,900))
	var sky:=Color("#326181").lerp(Color("#0C192F"),dusk)
	var horizon:=Color("#E3AA75").lerp(Color("#34445D"),dusk)
	var sea:=Color(Atlas.WATER[city]).lerp(Color("#061726"),dusk)
	# Only the transition turns amber. Fixed day/night modes keep their palette.
	var twilight:=maxf(0.0,sin(PI*dusk))
	sky=sky.lerp(Color("#463E74"),twilight)
	horizon=horizon.lerp(Color("#FF9957"),twilight)
	sea=sea.lerp(Color("#553F65"),0.68*twilight)
	var alpha:=1.0-smoothstep(0.55,1.0,dusk) if city==0 else 1.0
	gradient.colors=PackedColorArray([sky,horizon,sea,Color("#07151E")])
	gradient.offsets=PackedFloat32Array([0,0.44,0.46,1])
	draw_texture_rect(strip,Rect2(0,0,1600,900),false,Color(1,1,1,alpha))
	var sun:=Vector2(1321,198+55*dusk+97*twilight)
	var glow:=Color("#FFCD77").lerp(Color("#B7DBF7"),smoothstep(0.58,1.0,dusk))
	for i in range(7,0,-1):
		draw_circle(sun,43+10*i,Color(glow,(0.024+0.022*twilight)*alpha))
	draw_circle(sun,41,Color(Color("#FFE3AF").lerp(Color("#DFECFD"),dusk),0.84*alpha))
	for k in 58:
		var p:=Vector2(fmod(17+k*127.62,1600),fmod(18+k*133.21,265))
		draw_circle(p,1.2+k%2,Color(1,0.93,0.75,dusk*alpha*0.66))
	for layer in 2:
		var tone:=Color(sky.lerp(sea,0.43+layer*0.41),alpha)
		for j in 34:
			var x:=j*50.0-layer*19
			var t:=absf(sin(j*4.28+layer*1.64))
			var h:=45.0+(1-layer*0.57)*(68+81*t)
			if city==1:
				h*=1.33
				draw_rect(Rect2(x,411-h,52,h+1),tone)
				if j%3==1:
					draw_rect(Rect2(x+8,391-h,33,30),tone)
					draw_line(Vector2(x+26,388-h),Vector2(x+26,341-h),tone,3)
				for a in 3:
					for k in floori(h/19):
						if (a+k+j)%3==0:draw_rect(Rect2(x+6+a*14,422-h+k*17,8,5),Color(1,0.82,0.41,dusk*0.37))
			elif city==3:
				draw_colored_polygon(PackedVector2Array([Vector2(x-120,413),Vector2(x,411-h),Vector2(x+130,413)]),tone)
			else:
				h*=0.59
				draw_rect(Rect2(x,411-h,51,h+2),tone)
				draw_colored_polygon(PackedVector2Array([Vector2(x-9,412-h),Vector2(x+29,372-h),Vector2(x+59,412-h)]),tone)
				if j%3==1:
					var c:=Vector2(x+28,347-h)
					draw_line(c,Vector2(x+33,413),tone,7)
					if city==4:
						for i in 9:
							var v:=Vector2.RIGHT.rotated(i*TAU/9)
							draw_colored_polygon(PackedVector2Array([c,c+v*41+Vector2.UP*16,c+v*77+Vector2.DOWN*14]),tone)
					else:
						draw_circle(c,36,tone)
	for j in 146:
		var x:=fmod(j*171.464,1600)
		var y:=425+fmod(j*37.56,439)
		var reflection:=absf(x-1317)<44+0.21*(y-425)
		draw_rect(Rect2(x,y,8+j%36,2+j%2),Color(glow,(0.22+0.19*twilight)*alpha) if reflection else Color(0.39,0.74,0.8,0.086*alpha))
	draw_rect(Rect2(0,0,1600,900),Color(0.01,0.038,0.093,(0.25+0.15*dusk)*alpha))
