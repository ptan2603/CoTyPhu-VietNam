extends RefCounted
const Rules = preload("res://scripts/core/match_rules.gd")

const Paint = preload("res://scripts/board/inlay_mesh.gd")
const INK := Color("#102435")
const CREAM := Color("#FFF1CD")
const BUY := Color("#F3D7A2")
const GOLD := Color("#F5C777")
const RENT := Color("#153047")
const GROUPS := {
	"green":Color("#1D966B"),"gray":Color("#697991"),"blue":Color("#3279C5"),
	"red":Color("#D14340"),"pink":Color("#CA598B"),"yellow":Color("#E5A71D"),
	"orange":Color("#E36A27"),"brown":Color("#875037")
}
const GLAZE := {
	"start":Color("#F7BB5A"),"festival":Color("#95DED1"),"go_to_jail":Color("#F3AD88"),
	"jail":Color("#E9BD8F"),"chance":Color("#FFE1A3"),"fortune":Color("#B8E3D9"),
	"utility":Color("#DDEBD9"),"station":Color("#D9E6ED"),"tax":Color("#F4C7AD")
}
const TRIM := {
	"start":Color("#9C561A"),"festival":Color("#176E70"),"go_to_jail":Color("#903C2B"),
	"jail":Color("#8E4A24"),"chance":Color("#B36324"),"fortune":Color("#206969"),
	"utility":Color("#386F64"),"station":Color("#305D89"),"tax":Color("#91412A")
}
# Preserve full Vietnamese words and diacritics. Reflow without hard-coding prices.
const BREAKS := {
	"Tân Kỳ Tân Quý":"Tân Kỳ\nTân Quý", "Hoàng Văn Thụ":"Hoàng\nVăn Thụ",
	"Lê Đại Hành":"Lê Đại\nHành", "Nguyễn Tri Phương":"Nguyễn\nTri\nPhương",
	"Kha Vạn Cân":"Kha\nVạn Cân", "Phạm Thế Hiển":"Phạm\nThế Hiển",
	"Huỳnh Tấn Phát":"Huỳnh\nTấn Phát", "An Dương Vương":"An\nDương\nVương",
	"Nguyễn Văn Luông":"Nguyễn\nVăn\nLuông", "Hai Bà Trưng":"Hai Bà\nTrưng",
	"Võ Thị Sáu":"Võ Thị\nSáu","Lương Định Của":"Lương\nĐịnh Của"
}
const CORNERS := {0:"XUẤT PHÁT",20:"QUẢNG TRƯỜNG\nLỄ HỘI",30:"ĐI TÙ"}

static func fit(label: Label3D, w: float, h: float, limit: float) -> void:
	var font := ThemeDB.fallback_font
	var size := label.font_size
	var lines := label.text.split("\n")
	var width := 1.0
	for line in lines:
		width = maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
	var height := font.get_height(size)*lines.size()+label.line_spacing*(lines.size()-1)
	label.pixel_size = minf(limit/size,minf(w/(width+4.0),h/maxf(height,1.0)))

static func _text(parent: Node3D,key: String,value: String,pos: Vector3,w: float,h: float,limit: float,color: Color) -> Label3D:
	var l := Label3D.new()
	l.name = key
	l.text = value
	l.font_size = 80
	l.line_spacing = -5
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.rotation_degrees.x = -90
	l.position = pos
	l.modulate = color
	l.outline_size = 2 if key == "TilePrice" else 1
	l.outline_modulate = color
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	fit(l,w,h,limit)
	parent.add_child(l)
	return l

static func _icon(parent: Node3D,texture: Texture2D,p: Vector3,extent: float) -> MeshInstance3D:
	var icon := MeshInstance3D.new()
	icon.name = "TileIcon"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*extent
	icon.mesh = plane
	icon.position = p
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = texture
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.set_meta("minimum_map_light",0.72)
	icon.material_override = mat
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(icon)
	return icon

static func _price(tile: MeshInstance3D,y: float,dir: float,caption: String,tax: bool,geometry: Dictionary) -> void:
	var plate := Paint.new()
	# Per-board geometry only. Every tile retains its own material and text.
	var key := Vector2(y,dir)
	if not geometry.has(key):
		plate.plaque(0.898,0.368,0.083,y+0.008,0.698*dir,Color.WHITE)
		geometry[key] = plate.build()
	var face := plate.mount(tile,"PricePlate",0.86,geometry[key])
	var tint := Color("#843B2D") if tax else BUY
	face.material_override.albedo_color = tint
	var light := CREAM if tax else INK
	var label := _text(tile,"TilePrice",caption,Vector3(0,y+0.015,0.698*dir),0.832,0.347,0.27,light)
	if dir < 0: label.rotation_degrees.y = 180
	if not tax:
		var trim := Paint.new()
		var edge_key := Vector3(y,dir,1)
		if not geometry.has(edge_key):
			trim.frame(0.949,0.422,0.103,y+0.007,0.033,Color.WHITE,0.698*dir)
			# A colored tab on both shoulders remains visible next to tall buildings.
			for sign_value in [-1,1]:
				trim.stroke(Vector3(0.464*sign_value,y+0.006,-0.365*dir),Vector3(0.464*sign_value,y+0.006,0.426*dir),0.031,Color.WHITE)
			geometry[edge_key] = trim.build()
		var border := trim.mount(tile,"OwnerTrim",0.90,geometry[edge_key])
		border.visible = false

static func refresh_price(board: Node3D,tile: Node3D,price: Label3D,owned: bool,team: Color,flags: Array[String]) -> void:
	var plate := tile.get_node("PricePlate") as MeshInstance3D
	var edge := tile.get_node("OwnerTrim") as MeshInstance3D
	var bg := RENT if owned else BUY
	var ink := CREAM if owned else INK
	if "outage" in flags:
		bg = Color("#303143")
		ink = Color("#F1EAFE")
	elif "storm" in flags:
		bg = Color("#194877")
		ink = Color("#D8F5FF")
	elif "festival" in flags:
		bg = Color("#FFC644")
		ink = Color("#602612")
	elif "shield" in flags:
		bg = Color("#12554B")
		ink = Color("#D5FFDF")
	edge.visible = owned
	board.recolor(plate,bg)
	board.recolor(edge,team)
	price.modulate = ink
	price.outline_modulate = ink
	fit(price,0.832,0.347,0.27)

static func _corner(tile: MeshInstance3D,id: int,kind: String,y: float,icons: Dictionary) -> void:
	var edge: Color = TRIM[kind]
	var art := Paint.new()
	art.frame(1.82,1.82,0.133,y+0.005,0.035,edge)
	art.frame(1.704,1.704,0.10,y+0.005,0.018,edge)
	for i in 4:
		var a := i*PI*0.5
		var c := Vector3(0.737,y+0.006,0.737).rotated(Vector3.UP,a)
		art.ellipse(c,0.06,0.06,edge,4)
		art.ellipse(c+Vector3.UP*0.002,0.024,0.024,CREAM,8)
	art.mount(tile,"CornerInlay",0.65)
	if id == 10:
		# The original picture has two play zones matching get_jail_token_offset.
		var surface := _icon(tile,preload("res://assets/images/board/tiles/tile_jail.png"),Vector3(0,y+0.009,0),1.665)
		surface.name = "JailSurface"
		return
	var root := Node3D.new()
	root.name = "CornerVisuals"
	root.rotation_degrees.y = -45
	tile.add_child(root)
	_icon(root,icons[kind],Vector3(0,y+0.011,-0.285),0.91 if id==20 else 0.942)
	if id == 20:
		_text(root,"TileLabel","QUẢNG TRƯỜNG",Vector3(0,y+0.014,0.297),1.482,0.259,0.2,INK)
		_text(root,"FestivalLabel","LỄ HỘI",Vector3(0,y+0.014,0.586),0.958,0.307,0.231,INK)
	else:
		_text(root,"TileLabel",CORNERS[id],Vector3(0,y+0.014,0.389),1.304,0.341,0.265,INK)

static func decorate(tile: MeshInstance3D,id: int,data: Dictionary,icons: Dictionary,geometry: Dictionary = {}) -> void:
	var y := (tile.mesh as BoxMesh).size.y*0.5
	var kind := str(data.type)
	if id%10 == 0:
		_corner(tile,id,kind,y,icons)
		return
	var dir := -1.0 if id > 10 and id < 30 else 1.0
	var trim := Paint.new()
	var title := str(data.name)
	var color: Color = TRIM.get(kind,INK)
	var z := 0.034
	var depth := 0.85
	var limit := 0.239
	var width := 0.882
	var icon_key := kind
	var icon_size := 0.58
	var icon_z := -0.634
	if kind == "property":
		color = GROUPS.get(str(data.group),INK)
		title = BREAKS.get(title,title.replace(" ","\n"))
		trim.plaque(0.916,0.286,0.065,y+0.005,-0.736*dir,color)
		trim.band(Vector3(0,y+0.007,-0.558*dir),0.83,0.034,color)
		# Wrap the color over the bevel and down the sides of the slab.
		for s in [-1,1]:
			var a := Vector3(s*0.454,y+0.005,-0.852*dir)
			var b := Vector3(s*0.518,y-0.05,-0.852*dir)
			var along := Vector3.BACK*dir*0.35
			trim.quad(a,b,b+along,a+along,color)
			trim.quad(b,b+along,b+along-Vector3.UP*0.162,b-Vector3.UP*0.162,color.darkened(0.22))
		for i in [-1,0,1]:
			var p := Vector3(i*0.148,y+0.009,-0.736*dir)
			trim.ellipse(p,0.042 if i else 0.067,0.042 if i else 0.067,CREAM,4)
		trim.mount(tile,"GroupInlay",0.82)
	else:
		match kind:
			"station":
				title = title.replace("Bến xe ","Bến xe\n")
				icon_key = "bus_station"
			"utility":
				title = "Công ty\nđiện lực" if id==12 else "Công ty\ncấp nước"
				icon_key = "electricity" if id==12 else "water"
			"tax":
				title = "THUẾ\nTHU NHẬP" if id==4 else "THUẾ\nĐẶC BIỆT"
				icon_key = "income_tax" if id==4 else "special_tax"
				icon_z = 0.112
				icon_size = 0.665
				z = -0.568
				depth = 0.594
			"chance","fortune":
				title = title.to_upper()
				icon_z = 0.143
				icon_size = 0.844
				z = -0.585
				depth = 0.36
				trim.ellipse(Vector3(0,y+0.005,icon_z*dir),0.418,0.474,color)
				trim.ellipse(Vector3(0,y+0.007,icon_z*dir),0.386,0.436,CREAM)
				trim.ellipse(Vector3(0,y+0.006,0.749*dir),0.078,0.059,color,4)
				trim.band(Vector3(0,y+0.005,0.749*dir),0.594,0.024,color)
		if kind in ["station","utility"]:
			trim.plaque(0.898,0.534,0.086,y+0.005,-0.627*dir,color.lightened(0.54))
			trim.band(Vector3(0,y+0.006,-0.332*dir),0.76,0.027,color)
			depth = 0.638
		else:
			trim.frame(0.923,1.813,0.102,y+0.004,0.024,color)
			width = 0.835
		trim.mount(tile,"SpecialInlay",0.72)
		var icon := _icon(tile,icons[icon_key],Vector3(0,y+0.012,icon_z*dir),icon_size)
		if dir < 0: icon.rotation_degrees.y = 180
	var name := _text(tile,"TileLabel",title,Vector3(0,y+0.015,z*dir),width,depth,limit,INK)
	if dir < 0: name.rotation_degrees.y = 180
	var rate := int(data.get("tax_rate",0))
	if rate>0 and not Rules.tax_enabled(data):
		_price(tile,y,dir,"0%",true,geometry)
	elif rate > 0 or int(data.get("price",0)) > 0:
		_price(tile,y,dir,"%d%%" % rate if rate>0 else "$%d" % int(data.price),rate>0,geometry)
