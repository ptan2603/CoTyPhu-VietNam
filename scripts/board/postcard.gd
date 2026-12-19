extends Node3D
const Paint=preload("res://scripts/board/inlay_mesh.gd")
const Land=preload("res://scripts/board/landmarks.gd")
const Atlas=preload("res://scripts/board/destinations.gd")
const View=preload("res://scripts/board/waterfront.gd")
const Pavilion=preload("res://scripts/board/river_pavilion.gd")
var city:int
var hour:int
var time:=0.0
var moving:=true
var thumb:=false
var trees:Array[Node3D]=[]
var boats:Array[Node3D]=[]
var cars:Array[Node3D]=[]
var view:View
var water:MeshInstance3D
var ripples:MeshInstance3D
var lamps:MeshInstance3D
var art:MeshInstance3D
var night:=0.0
var goal:=0.0
var tick:=0.0

func install(parent:Node3D,index:int,setting:int,mini:=false)->void:
	city=index
	hour=setting
	thumb=mini
	name="Destination"
	parent.add_child(self)
	position.z=-1.66
	if city==0:
		Pavilion.new().install(parent)
		art=parent.get_node("LanternBridge")
	Land.new().install(self,city)
	lamps=get_node("Lamps")
	if city!=0: art=get_node("Landmark")
	for i in 4:
		var tree:=Land.new()
		tree.tree(city in [1,3,4],Color("#318461") if i%2 else Color("#2BA072"))
		var item:=tree.mount(self,"Tree%d"%i,0.7)
		var distance:float=[2.37,2.28,1.61,2.53,1.39][city]
		item.position=Vector3((-1 if i<2 else 1)*(distance-(i%2)*0.318),0.081,-0.13-(i%2)*0.47)
		item.scale=Vector3.ONE*([0.64,0.79,0.91,0.61,1.19][city]-(i%2)*0.17)
		trees.append(item)
	if city in [1,3]:
		for i in 2:
			var m:=Land.new()
			m.car(Color("#F36A52") if i==0 else Color("#FFE89F"))
			var car:=m.mount(self,"Taxi%d"%i,0.8)
			if i==1: car.rotation.y=PI
			cars.append(car)
	if city!=1:
		for i in (3 if city==4 else 1):
			var m:=Land.new()
			m.skiff([Color("#F4A742"),Color("#2AC6B4"),Color("#D94D39")][i],city==4)
			var boat:=m.mount(self,"Sampan%d"%i,0.76)
			boat.scale=Vector3.ONE*([0.47,0,0.56,0.59,0.84][city]-i*0.079)
			boats.append(boat)
	if not mini:
		add_to_group("ctp_ambient")
		water=parent.get_parent().get_node("CenterArea")
		# One batched mesh, clear of the title, cards and the playable ring.
		var glints:=Paint.new()
		for side in [-1.0,1.0]:
			for n in 5:
				var x:float=side*(3.24+0.52*sin(n*4.38+side))
				var z:float=-0.94+n*0.53
				var p:=Vector3(x,0.051,z)
				glints.band(p,0.26+0.07*cos(n*1.9),0.019,Color(Atlas.SHINE[city]))
				glints.band(p+Vector3(0.08,0,0.06),0.11,0.015,Color("#C1A772") if n%3==1 else Color(Atlas.SHINE[city]))
		ripples=glints.mount(parent,"RiverGlints",0.65)
	set_round(1,true)
	_pose()
	apply_detail()

func panorama(layer:CanvasLayer)->void:
	view=View.new()
	view.city=city
	layer.add_child(view)
	_light()

func set_round(n:int,snap:=false)->void:
	goal=1.0 if Atlas.night(city,hour,n) else 0.0
	if snap or not moving:
		if night!=goal or snap:
			night=goal
			_light()

func apply_detail()->void:
	moving=not thumb and bool(Engine.get_meta("ctp_night_fx",true))
	set_process(moving)
	if not moving:
		night=goal
		_light()

func _shade(item:MeshInstance3D,noon:Color,evening:Color)->void:
	var mat:=item.material_override as StandardMaterial3D
	var tone:=noon.lerp(evening,night)
	var sunset:=maxf(0.0,sin(PI*night))
	tone=tone.lerp(Color("#FFD1A4") if item==art else Color("#F3B2B8"),sunset*0.5)
	mat.set_meta("tile_effect_tint",tone)
	if thumb:
		mat.albedo_color=tone
	else:
		var light:=maxf(float(mat.get_meta("minimum_map_light",0.0)),float(Engine.get_meta("ctp_map_brightness",100))*0.01)
		mat.albedo_color=Color(minf(light*tone.r,1),minf(light*tone.g,1),minf(light*tone.b,1))

func _light()->void:
	lamps.visible=night>0.45
	_shade(art,Color.WHITE,Color("#DCD9F4") if city!=0 else Color.WHITE)
	if water: _shade(water,Color.WHITE,Color("#BCC4E2") if city!=0 else Color.WHITE)
	if view:
		view.dusk=night
		view.queue_redraw()

func _pose()->void:
	if ripples:
		ripples.position=Vector3(0.093*sin(time*0.77),0,0.048*cos(time*0.82))
	for i in trees.size():
		trees[i].rotation.z=0.055*sin(time*1.61+i*1.88)+0.01*sin(time*4+i)
	for i in boats.size():
		var t:=time*0.43+i*1.89
		var b:=boats[i]
		var x:float=[-1.78,0.0,1.61,-1.26,-1.32+i*1.326][city]
		var z:float=[0.936,0,1.02,0.92,0.49 if i!=1 else 0.94][city]
		b.position=Vector3(x+sin(t)*(0.245 if city==4 else 0.53),0.071+sin(t*3.3)*0.014,z+0.056*cos(t))
		b.rotation=Vector3(0.045*sin(t*3.1),sin(t)*0.19+0.18*(1-i),0.028*cos(t*3.9))
	for i in cars.size():
		var d:=1.0 if i==0 else -1.0
		var u:=fmod(0.21+i*0.24+time*0.112,1.0)
		var c:=cars[i]
		c.position=Vector3((u*2-1)*2.224*d,0.102 if city==1 else 0.467,(0.803 if city==1 else 0.089)+d*(0.115 if city==1 else 0.081))
		c.scale=Vector3.ONE*clampf(minf(u,1.0-u)*18,0.001,1)*(1.0 if city==1 else 0.72)

func _process(delta:float)->void:
	tick+=delta
	if tick<1.0/30: return
	time=fmod(time+tick,3600)
	if night!=goal:
		night=move_toward(night,goal,tick/4.0)
		_light()
	_pose()
	tick=0
