extends "res://scripts/pho_hoi/identity.gd"

const STAGES := ["Đất trống", "Nhà nhỏ", "Nhà phố", "Biệt thự", "Khách sạn"]
const CAST := [
	preload("res://assets/pho_hoi/characters/dai_gia.glb"),
	preload("res://assets/pho_hoi/characters/doanh_nhan.glb"),
	preload("res://assets/pho_hoi/characters/nong_dan.glb"),
	preload("res://assets/pho_hoi/characters/sinh_vien.glb"),
	preload("res://assets/pho_hoi/characters/dau_bep.glb"),
	preload("res://assets/pho_hoi/characters/ninja.glb"),
	preload("res://assets/pho_hoi/characters/robot.glb"),
	preload("res://assets/pho_hoi/characters/meo_than_tai.glb"),
]
const FACES := [
	preload("res://assets/pho_hoi/portraits/dai_gia.png"),
	preload("res://assets/pho_hoi/portraits/doanh_nhan.png"),
	preload("res://assets/pho_hoi/portraits/nong_dan.png"),
	preload("res://assets/pho_hoi/portraits/sinh_vien.png"),
	preload("res://assets/pho_hoi/portraits/dau_bep.png"),
	preload("res://assets/pho_hoi/portraits/ninja.png"),
	preload("res://assets/pho_hoi/portraits/robot.png"),
	preload("res://assets/pho_hoi/portraits/meo_than_tai.png"),
]
const BUILDINGS := [
	preload("res://assets/pho_hoi/buildings/dat_trong.glb"),
	preload("res://assets/pho_hoi/buildings/nha_nho.glb"),
	preload("res://assets/pho_hoi/buildings/nha_pho.glb"),
	preload("res://assets/pho_hoi/buildings/biet_thu.glb"),
	preload("res://assets/pho_hoi/buildings/khach_san.glb"),
	preload("res://assets/pho_hoi/buildings/ben_xe.glb"),
	preload("res://assets/pho_hoi/buildings/dien.glb"),
	preload("res://assets/pho_hoi/buildings/nuoc.glb"),
]
const CARDS := [
	preload("res://assets/pho_hoi/stages/dat_trong.png"),
	preload("res://assets/pho_hoi/stages/nha_nho.png"),
	preload("res://assets/pho_hoi/stages/nha_pho.png"),
	preload("res://assets/pho_hoi/stages/biet_thu.png"),
	preload("res://assets/pho_hoi/stages/khach_san.png"),
	preload("res://assets/pho_hoi/stages/ben_xe.png"),
	preload("res://assets/pho_hoi/stages/dien.png"),
	preload("res://assets/pho_hoi/stages/nuoc.png"),
]

static func building_id(kind: String, tile_id: int, level: int) -> int:
	if kind == "station":
		return 5
	if kind == "utility":
		return 6 if tile_id == 12 else 7
	return clampi(level, 0, 4)

static func portrait(index: int, width: int) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = FACES[index]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(width, width)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon

# Six team colors × three named materials shared across all instances.
static var color_materials: Dictionary = {}

static func model(scene: PackedScene, color: Color) -> Node3D:
	var instance := scene.instantiate() as Node3D
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		part.layers = 2
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(i) as StandardMaterial3D
			if material == null or material.resource_name not in ["Team", "Owner", "OwnerDark"]:
				continue
			var key := material.resource_name + color.to_html()
			if not color_materials.has(key):
				var local := material.duplicate() as StandardMaterial3D
				local.albedo_color = color.darkened(0.36) if material.resource_name == "OwnerDark" else color
				color_materials[key] = local
			part.set_surface_override_material(i, color_materials[key])
	return instance
