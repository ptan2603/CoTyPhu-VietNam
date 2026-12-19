extends RefCounted
# A batch of opaque, unlit facets. All coordinates use board units.
var vertices := PackedVector3Array()
var colors := PackedColorArray()

func tri(a: Vector3,b: Vector3,c: Vector3,tone: Color) -> void:
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for i in 3: colors.append(tone)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color) -> void:
	tri(a,b,c,tone)
	tri(a,c,d,tone)

func stroke(a: Vector3,b: Vector3,w: float,tone: Color) -> void:
	var off := (b-a).cross(Vector3.UP).normalized() * w * 0.5
	quad(a-off,a+off,b+off,b-off,tone)

func band(p: Vector3,w: float,d: float,tone: Color) -> void:
	stroke(p-Vector3.RIGHT*w*0.5,p+Vector3.RIGHT*w*0.5,d,tone)

func ellipse(p: Vector3,rx: float,rz: float,tone: Color,n: int = 32) -> void:
	var a := p+Vector3(rx,0,0)
	for i in range(1,n+1):
		var t := TAU*i/n
		var b := p+Vector3(rx*cos(t),0,rz*sin(t))
		tri(p,a,b,tone)
		a = b

func ring(w: float,d: float,r: float,y: float,z: float = 0.0) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for i in 4:
		var x0 := (w*0.5-r)*(1 if i < 2 else -1)
		var z0 := (d*0.5-r)*(1 if i in [1,2] else -1)
		for j in 6:
			var a := (i-1+j/5.0)*PI*0.5
			pts.append(Vector3(x0+r*cos(a),y,z+z0+r*sin(a)))
	return pts

func join(a: PackedVector3Array,b: PackedVector3Array,tone: Color) -> void:
	for i in a.size():
		var j := (i+1)%a.size()
		quad(a[i],a[j],b[j],b[i],tone)

func frame(w: float,d: float,r: float,y: float,line: float,tone: Color,z := 0.0) -> void:
	join(ring(w,d,r,y,z),ring(w-line*2,d-line*2,maxf(0.002,r-line),y,z),tone)

func plaque(w: float,d: float,r: float,y: float,z: float,tone: Color) -> void:
	var pts := ring(w,d,r,y,z)
	for i in pts.size():
		tri(Vector3(0,y,z),pts[i],pts[(i+1)%pts.size()],tone)

func block(p: Vector3,size: Vector3,tone: Color) -> void:
	var x := Vector3.RIGHT*size.x*0.5
	var y := Vector3.UP*size.y*0.5
	var z := Vector3.BACK*size.z*0.5
	quad(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,tone)
	quad(p-x+y-z,p+x+y-z,p+x+y+z,p-x+y+z,tone.lightened(0.16))
	for s in [-1.0,1.0]:
		var q: Vector3 = p+s*x
		quad(q-y-z,q-y+z,q+y+z,q+y-z,tone.darkened(0.23))
	quad(p-x-y-z,p+x-y-z,p+x+y-z,p-x+y-z,tone.darkened(0.26))

func build() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func mount(parent: Node3D, title: String, min_light := 0.0, shared: ArrayMesh = null) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = shared if shared != null else build()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.set_meta("minimum_map_light",min_light)
	item.material_override = paint
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(item)
	return item
