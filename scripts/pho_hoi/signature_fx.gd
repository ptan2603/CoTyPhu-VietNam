extends MultiMeshInstance3D

# One draw per active character. Glyphs are generated once, with no random draws.
const COLORS := ["ffca31","92ee63","62dcff","ff8245","ffd570","ff9add","60f1dc","ff6047","ffdf65"]
static var library := {}
var identity := 0
var symbol := -1

static func glyph(index: int) -> ArrayMesh:
	if library.has(index): return library[index]
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color := Color(COLORS[index])
	var steps: int = [12,12,32,8,4,10,16,12,10][index]
	for j in steps:
		var points: Array[Vector3] = []
		for i in [j,j+1]:
			var angle: float = TAU*i/steps + PI/2.0
			var p := Vector3(cos(angle),sin(angle),0.0)
			match index:
				0: p *= 1.0 if i%2==0 else 0.46
				1: p.x *= 0.52
				2: p.y *= 0.69
				3:
					p *= 1.0 if i%2==0 else 0.29
					p.x += p.y*0.34
				4: p.x *= 0.70
				5,8: p *= 1.0 if i%2==0 else 0.48
				6:
					p.x *= 0.66
					p.y += 0.24*p.y*p.y
				7: p *= 1.0 if i%3==0 else 0.36
			points.append(p)
		var inside := 0.72 if index==2 or index==6 else 0.0
		var a := points[0]
		var b := points[1]
		for v in [a*inside,a,b,b,b*inside,a*inside]:
			brush.set_color(color if v.length()>0.64 else Color("#fff8c7"))
			brush.add_vertex(v)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	brush.set_material(paint)
	var mesh := brush.commit()
	library[index] = mesh
	return mesh

func setup(id: int) -> void:
	identity = id
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = 6

func show_pose(t: float, dizzy: bool, weight: float) -> void:
	visible = weight > 0.015
	if not visible: return
	var chosen := 8 if dizzy else identity
	if chosen != symbol:
		symbol = chosen
		multimesh.mesh = glyph(symbol)
	var count := 3 if dizzy else 6
	multimesh.visible_instance_count = count
	for i in count:
		var angle := TAU*(t*(1.7 if dizzy else 0.45)+float(i)/count)
		var at := Vector3(cos(angle)*0.89,2.24+0.11*sin(angle*2.0),sin(angle)*0.74)
		if not dizzy:
			var u := fmod(t*1.3 + i*0.41,1.0)
			at = Vector3((1.0 if i%2==0 else -1.0)*(0.87+0.31*sin(PI*u)),0.45+1.88*u,0.33*sin(angle))
		var size := weight*(0.135+0.034*cos(angle*3.0))
		var rot := Basis(Vector3.BACK,angle if identity!=6 else sin(angle)*0.28)
		multimesh.set_instance_transform(i,Transform3D(rot.scaled(Vector3.ONE*size),at))
