extends "res://scripts/pho_hoi/identity.gd"

const STAGES := ["Đất trống", "Nhà nhỏ", "Nhà phố", "Biệt thự", "Khách sạn"]
const CAST := [
	preload("res://assets/pho_hoi/cast38/be_dua.glb"),
	preload("res://assets/pho_hoi/cast38/ban_khi.glb"),
	preload("res://assets/pho_hoi/cast38/gojo.glb"),
	preload("res://assets/pho_hoi/cast38/meo_chop.glb"),
	preload("res://assets/pho_hoi/cast38/nu_hoang_nile.glb"),
	preload("res://assets/pho_hoi/cast38/sao_bang.glb"),
	preload("res://assets/pho_hoi/cast38/stitch.glb"),
	preload("res://assets/pho_hoi/cast38/thuyen_truong_so.glb"),
]
const FACES := [
	preload("res://assets/pho_hoi/faces38/be_dua.png"),
	preload("res://assets/pho_hoi/faces38/ban_khi.png"),
	preload("res://assets/pho_hoi/faces38/gojo.png"),
	preload("res://assets/pho_hoi/faces38/meo_chop.png"),
	preload("res://assets/pho_hoi/faces38/nu_hoang_nile.png"),
	preload("res://assets/pho_hoi/faces38/sao_bang.png"),
	preload("res://assets/pho_hoi/faces38/stitch.png"),
	preload("res://assets/pho_hoi/faces38/thuyen_truong_so.png"),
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

# Character ids are stable across local games, bot seats and network snapshots.
const ESTATE_NAMES := ["Vườn Dứa", "Xóm Nhà Cây", "Thành Vô Cực", "Trạm Sấm Chớp", "Cung Điện Nile", "Trạm Ngân Hà", "Vịnh Hawaii", "Pháo Đài Sọ"]
const ESTATE_MODELS := [
	[
		preload("res://assets/pho_hoi/estates41/models/dua_0.glb"),
		preload("res://assets/pho_hoi/estates41/models/dua_1.glb"),
		preload("res://assets/pho_hoi/estates41/models/dua_2.glb"),
		preload("res://assets/pho_hoi/estates41/models/dua_3.glb"),
		preload("res://assets/pho_hoi/estates41/models/dua_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates41/models/khi_0.glb"),
		preload("res://assets/pho_hoi/estates41/models/khi_1.glb"),
		preload("res://assets/pho_hoi/estates41/models/khi_2.glb"),
		preload("res://assets/pho_hoi/estates41/models/khi_3.glb"),
		preload("res://assets/pho_hoi/estates41/models/khi_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates41/models/gojo_0.glb"),
		preload("res://assets/pho_hoi/estates41/models/gojo_1.glb"),
		preload("res://assets/pho_hoi/estates41/models/gojo_2.glb"),
		preload("res://assets/pho_hoi/estates41/models/gojo_3.glb"),
		preload("res://assets/pho_hoi/estates41/models/gojo_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates42/models/meo_0.glb"),
		preload("res://assets/pho_hoi/estates42/models/meo_1.glb"),
		preload("res://assets/pho_hoi/estates42/models/meo_2.glb"),
		preload("res://assets/pho_hoi/estates42/models/meo_3.glb"),
		preload("res://assets/pho_hoi/estates42/models/meo_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates42/models/nile_0.glb"),
		preload("res://assets/pho_hoi/estates42/models/nile_1.glb"),
		preload("res://assets/pho_hoi/estates42/models/nile_2.glb"),
		preload("res://assets/pho_hoi/estates42/models/nile_3.glb"),
		preload("res://assets/pho_hoi/estates42/models/nile_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates42/models/sao_0.glb"),
		preload("res://assets/pho_hoi/estates42/models/sao_1.glb"),
		preload("res://assets/pho_hoi/estates42/models/sao_2.glb"),
		preload("res://assets/pho_hoi/estates42/models/sao_3.glb"),
		preload("res://assets/pho_hoi/estates42/models/sao_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates42/models/aloha_0.glb"),
		preload("res://assets/pho_hoi/estates42/models/aloha_1.glb"),
		preload("res://assets/pho_hoi/estates42/models/aloha_2.glb"),
		preload("res://assets/pho_hoi/estates42/models/aloha_3.glb"),
		preload("res://assets/pho_hoi/estates42/models/aloha_4.glb"),
	],
	[
		preload("res://assets/pho_hoi/estates42/models/so_0.glb"),
		preload("res://assets/pho_hoi/estates42/models/so_1.glb"),
		preload("res://assets/pho_hoi/estates42/models/so_2.glb"),
		preload("res://assets/pho_hoi/estates42/models/so_3.glb"),
		preload("res://assets/pho_hoi/estates42/models/so_4.glb"),
	],
]
const ESTATE_CARDS := [
	[
		preload("res://assets/pho_hoi/estates41/cards/dua_0.png"),
		preload("res://assets/pho_hoi/estates41/cards/dua_1.png"),
		preload("res://assets/pho_hoi/estates41/cards/dua_2.png"),
		preload("res://assets/pho_hoi/estates41/cards/dua_3.png"),
		preload("res://assets/pho_hoi/estates41/cards/dua_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates41/cards/khi_0.png"),
		preload("res://assets/pho_hoi/estates41/cards/khi_1.png"),
		preload("res://assets/pho_hoi/estates41/cards/khi_2.png"),
		preload("res://assets/pho_hoi/estates41/cards/khi_3.png"),
		preload("res://assets/pho_hoi/estates41/cards/khi_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates41/cards/gojo_0.png"),
		preload("res://assets/pho_hoi/estates41/cards/gojo_1.png"),
		preload("res://assets/pho_hoi/estates41/cards/gojo_2.png"),
		preload("res://assets/pho_hoi/estates41/cards/gojo_3.png"),
		preload("res://assets/pho_hoi/estates41/cards/gojo_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates42/cards/meo_0.png"),
		preload("res://assets/pho_hoi/estates42/cards/meo_1.png"),
		preload("res://assets/pho_hoi/estates42/cards/meo_2.png"),
		preload("res://assets/pho_hoi/estates42/cards/meo_3.png"),
		preload("res://assets/pho_hoi/estates42/cards/meo_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates42/cards/nile_0.png"),
		preload("res://assets/pho_hoi/estates42/cards/nile_1.png"),
		preload("res://assets/pho_hoi/estates42/cards/nile_2.png"),
		preload("res://assets/pho_hoi/estates42/cards/nile_3.png"),
		preload("res://assets/pho_hoi/estates42/cards/nile_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates42/cards/sao_0.png"),
		preload("res://assets/pho_hoi/estates42/cards/sao_1.png"),
		preload("res://assets/pho_hoi/estates42/cards/sao_2.png"),
		preload("res://assets/pho_hoi/estates42/cards/sao_3.png"),
		preload("res://assets/pho_hoi/estates42/cards/sao_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates42/cards/aloha_0.png"),
		preload("res://assets/pho_hoi/estates42/cards/aloha_1.png"),
		preload("res://assets/pho_hoi/estates42/cards/aloha_2.png"),
		preload("res://assets/pho_hoi/estates42/cards/aloha_3.png"),
		preload("res://assets/pho_hoi/estates42/cards/aloha_4.png"),
	],
	[
		preload("res://assets/pho_hoi/estates42/cards/so_0.png"),
		preload("res://assets/pho_hoi/estates42/cards/so_1.png"),
		preload("res://assets/pho_hoi/estates42/cards/so_2.png"),
		preload("res://assets/pho_hoi/estates42/cards/so_3.png"),
		preload("res://assets/pho_hoi/estates42/cards/so_4.png"),
	],
]

static func estate_id(character: int, stage: int) -> int:
	return character if character >= 0 and character < ESTATE_NAMES.size() and stage in range(5) else -1

static func estate_scene(character: int, stage: int) -> PackedScene:
	var style := estate_id(character, stage)
	return ESTATE_MODELS[style][stage] if style >= 0 else BUILDINGS[stage]

static func estate_card(character: int, stage: int) -> Texture2D:
	var style := estate_id(character, stage)
	return ESTATE_CARDS[style][stage] if style >= 0 else CARDS[stage]

# Reuse the original material on character meshes. Only construction meshes
# soften the highlights on broad walls and saturated roof tiles.
static var estate_paints: Dictionary = {}
static func estate(character: int, stage: int, color: Color) -> Node3D:
	var prop := model(estate_scene(character,stage), color)
	prop.set_meta("estate",estate_id(character,stage))
	prop.set_meta("stage",stage)
	for node in prop.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as StandardMaterial3D
			if source == null: continue
			if not estate_paints.has(source):
				var paint := source.duplicate() as StandardMaterial3D
				if source.resource_name not in ["Owner","OwnerDark","Team"]:
					paint.albedo_color = source.albedo_color.darkened(0.09)
				paint.metallic_specular = 0.20
				paint.roughness = maxf(0.65,paint.roughness)
				estate_paints[source] = paint
			part.set_surface_override_material(i,estate_paints[source])
	return prop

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
