
class_name BuildingManager
extends Node

const MAX_HOUSES: int = 3
const HOTEL_LEVEL: int = MAX_HOUSES + 1
const Visuals = preload("res://scripts/board/board_visuals.gd")
# Ordered by construction level. Do not preload: isolated game tools can still
# load the manager without artwork, and a missing asset has a compact fallback.
const HOUSE_ART := [
	"res://assets/images/board/buildings/hoi_an_house_1.png",
	"res://assets/images/board/buildings/hoi_an_house_2.png",
	"res://assets/images/board/buildings/hoi_an_house_3.png",
	"res://assets/images/board/buildings/hoi_an_hotel.png",
]
const HOUSE_CANVAS_PX := Vector2(512.0, 512.0)
const HOUSE_ANCHOR_PX := Vector2(256.0, 432.0)
const HOUSE_PIXEL_SIZE := 0.00168

signal building_changed(tile_id: int)

@onready var board = $"../Board"
@onready var player_manager = $"../PlayerManager"
@onready var property_manager = $"../PropertyManager"
@onready var turn_manager = $"../TurnManager"

# Key: ID o dat
# Value: Cap do xay dung (0 - 4)
var building_levels: Dictionary = {}

# Cac mo hinh nha tren ban co
var building_models: Dictionary = {}
var model_signatures: Dictionary = {}
var _house_textures: Dictionary = {}
var _art_envelope := Rect2()


func _ready() -> void:
	property_manager.ownership_changed.connect(
		_on_ownership_changed
	)
	get_viewport().size_changed.connect(_refresh_house_display)
	print("[Building] Classic3D-only v2 active (house levels 1-3)")


func get_level(tile_id: int) -> int:
	return int(
		building_levels.get(tile_id, 0)
	)


func get_level_text(tile_id: int) -> String:
	var level: int = get_level(tile_id)

	if level == 0:
		return "Đất trống"

	if level == HOTEL_LEVEL:
		return "1 khách sạn"

	return "%d nhà" % level


func get_group_tiles(group: String) -> Array[int]:
	var result: Array[int] = []

	if group.is_empty():
		return result

	for tile_id in range(40):
		var tile: Dictionary = \
			BoardDataManager.get_tile(tile_id)

		if str(tile.get("type", "")) != "property":
			continue

		if str(tile.get("group", "")) == group:
			result.append(tile_id)

	return result


func owns_full_group(
	player_id: int,
	tile_id: int
) -> bool:

	if player_id < 0:
		return false

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return false

	var group: String = \
		str(tile.get("group", ""))

	var group_tiles: Array[int] = \
		get_group_tiles(group)

	if group_tiles.is_empty():
		return false

	for id in group_tiles:
		if property_manager.get_owner_id(id) != player_id:
			return false

	return true


func get_build_cost(tile_id: int, count: int = 1) -> int:
	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return 0

	var level: int = get_level(tile_id)

	if level >= HOTEL_LEVEL or count < 1 or count > (2 if level == 0 else 1):
		return 0

	if level == MAX_HOUSES:
		return int(tile.get("hotel_price", 0))

	return count * int(tile.get("house_price", 0))


func is_build_phase() -> bool:
	if player_manager.is_moving:
		return false

	return (
		turn_manager.can_roll()
		or turn_manager.can_end_turn()
	)



func get_build_error(
	player_id: int,
	tile_id: int,
	count: int = 1
) -> String:

	if player_manager.active_player_index != player_id:
		return "Chưa đến lượt của bạn"

	var player: PlayerData = \
		player_manager.get_player(player_id)

	if player == null:
		return "Không tìm thấy người chơi"

	if player.is_bankrupt:
		return "Người chơi đã phá sản"

	if player.is_in_jail:
		return "Người chơi đang ở tù"

	# Chi nang cap trong giai doan xu ly o dich
	if turn_manager.current_state != \
		TurnManager.TurnState.RESOLVING_TILE:
		return "Chưa đến thời điểm nâng cấp"

	# Phai dung dung tai o dat
	if player.tile_position != tile_id:
		return "Bạn chưa đứng tại ô đất này"

	var tile: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	if str(tile.get("type", "")) != "property":
		return "Ô này không thể xây nhà"

	if property_manager.get_owner_id(tile_id) != player_id:
		return "Bạn không sở hữu ô đất này"
		
	
	var level: int = get_level(tile_id)

	if level >= HOTEL_LEVEL:
		return "Đã đạt cấp tối đa"

	var cost: int = get_build_cost(tile_id, count)

	if cost <= 0:
		return "Chưa có dữ liệu giá nâng cấp"

	if not player.can_afford(cost):
		return "Không đủ tiền nâng cấp"

	return ""



func can_build(player_id: int, tile_id: int, count: int = 1) -> bool:
	return get_build_error(player_id, tile_id, count).is_empty()


func build(player_id: int, tile_id: int, count: int = 1) -> bool:

	if not can_build(player_id, tile_id, count):
		return false

	var player: PlayerData = \
		player_manager.get_player(player_id)

	var cost: int = get_build_cost(tile_id, count)

	if not player.remove_money(cost):
		return false

	var new_level: int = \
		get_level(tile_id) + count

	building_levels[tile_id] = new_level

	update_building_model(tile_id)
	property_manager.update_ownership_marker(tile_id)

	building_changed.emit(tile_id)

	print(
		"[Building] ",
		player.player_name,
		" upgraded tile ",
		tile_id,
		" to level ",
		new_level,
		" for $",
		cost
	)

	return true


func clear_buildings(tile_id: int) -> void:
	building_levels.erase(tile_id)

	update_building_model(tile_id)
	property_manager.update_ownership_marker(tile_id)

	building_changed.emit(tile_id)


func _on_ownership_changed(tile_id: int) -> void:
	if property_manager.get_owner_id(tile_id) == -1:
		clear_buildings(tile_id)
	else:
		update_building_model(tile_id)


func update_building_model(tile_id: int) -> void:
	var signature := "%d:%d" % [property_manager.get_owner_id(tile_id), get_level(tile_id)]
	if model_signatures.get(tile_id, "") == signature:
		return
	model_signatures[tile_id] = signature
	# Xoa mo hinh cu
	if building_models.has(tile_id):
		var old_model = building_models[tile_id]

		if is_instance_valid(old_model):
			if property_manager.get_owner_id(tile_id) < 0 and not old_model.has_node("HoiAnBuilding") and not old_model.has_node("ClassicHouses"):
				var retire: Tween = old_model.create_tween()
				retire.tween_property(old_model, "scale", Vector3(0.05, 0.05, 0.05), 0.22)
				retire.tween_callback(old_model.queue_free)
			else:
				# Detach immediately so the new level keeps the stable node name
				# and the previous house never overlaps a hotel or a resale.
				old_model.hide()
				old_model.get_parent().remove_child(old_model)
				old_model.queue_free()

		building_models.erase(tile_id)

	var level: int = get_level(tile_id)

	var is_station: bool = str(BoardDataManager.get_tile(tile_id).get("type", "")) == "station"
	var is_utility: bool = str(BoardDataManager.get_tile(tile_id).get("type", "")) == "utility"
	if not is_station and not is_utility and str(BoardDataManager.get_tile(tile_id).get("type", "")) != "property":
		return

	var owner: PlayerData = player_manager.get_player(property_manager.get_owner_id(tile_id))
	if owner == null:
		return

	if tile_id < 0:
		return

	if tile_id >= board.tile_positions.size():
		return

	var root := Node3D.new()

	root.name = "Buildings_%d" % tile_id

	board.add_child(root)

	root.position = board.tile_positions[tile_id]

	root.rotation_degrees.y = \
		board.get_tile_rotation(tile_id)

	building_models[tile_id] = root
	# Preserve the scale-in of the old props, not the camera-facing plane.
	# A nonuniform parent scale would tilt and move the anchored artwork.
	if is_station or is_utility or level == 0:
		root.scale = Vector3(0.85, 0.08, 0.85)
		var appear := root.create_tween()
		appear.tween_property(root, "scale", Vector3.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_station:
		create_station(root, owner.player_color, tile_id > 10 and tile_id < 30)
		return

	if is_utility:
		create_utility(root, owner.player_color, tile_id > 10 and tile_id < 30, tile_id == 12)
		return

	if level == 0:
		create_vacant_land(root, owner.player_color, tile_id > 10 and tile_id < 30)
		return

	# A house is always actual 3D geometry, on every display size.
	# Never create a PNG quad or a numeric badge for levels 1-3.
	if level >= 1 and level <= MAX_HOUSES:
		_create_classic_houses(root, level, tile_id, owner.player_color)
		return

	# Keep the existing hotel renderer unchanged.
	if level == HOTEL_LEVEL:
		_create_house_art(root, level, tile_id)


func _create_classic_houses(parent: Node3D, level: int, tile_id: int, color: Color) -> void:
	var houses := Node3D.new()
	houses.name = "ClassicHouses"
	parent.add_child(houses)
	# Same spacing and placement as the original cream-wall 3D houses.
	var far_side: bool = tile_id > 10 and tile_id < 30
	var direction: float = -1.0 if far_side else 1.0
	for i in range(level):
		var x: float = (float(i) - float(level - 1) / 2.0) * 0.25
		create_house(houses, Vector3(x, 0.005, -0.73 * direction), color, far_side)


func create_house(parent: Node3D, house_position: Vector3, color: Color, far_side: bool) -> void:
	var house := Node3D.new()
	parent.add_child(house)
	house.position = house_position
	# Use the original footprint on the 1.07-wide tile.
	house.scale = Vector3(1.05, 1.40, 1.35)
	if far_side:
		house.rotation_degrees.y = 180.0
	Visuals.box(house, Vector3(0.23, 0.035, 0.27), Vector3(0, 0.0175, 0), color.darkened(0.25))
	Visuals.box(house, Vector3(0.19, 0.20, 0.23), Vector3(0, 0.135, 0), Color("#FFF0D8"))
	# Two sloped roof panels, with an overhang and owner-colored trim.
	for side in [-1.0, 1.0]:
		var roof := Visuals.box(house, Vector3(0.16, 0.045, 0.28), Vector3(side * 0.057, 0.265, 0), color if side > 0 else color.darkened(0.16))
		roof.rotation_degrees.z = -side * 35.0
	Visuals.box(house, Vector3(0.19, 0.035, 0.235), Vector3(0, 0.225, 0), color)
	Visuals.box(house, Vector3(0.055, 0.105, 0.012), Vector3(0, 0.0875, 0.121), color.darkened(0.25))
	for x in [-0.058, 0.058]:
		Visuals.box(house, Vector3(0.04, 0.055, 0.012), Vector3(x, 0.155, 0.121), Color("#79B8D5"))
	for side in [-1.0, 1.0]:
		Visuals.box(house, Vector3(0.012, 0.065, 0.065), Vector3(side * 0.101, 0.15, 0), Color("#79B8D5"))


func _house_texture(level: int) -> Texture2D:
	if not _house_textures.has(level):
		var path: String = HOUSE_ART[level - 1]
		if ResourceLoader.exists(path, "Texture2D"):
			_house_textures[level] = load(path) as Texture2D
	return _house_textures.get(level)


func _create_house_art(parent: Node3D, level: int, tile_id: int) -> void:
	if level < 1 or level > HOTEL_LEVEL:
		return
	parent.set_meta("house_tile", tile_id)
	var footprint := Vector3(0, 0.014, 0.80 if tile_id > 10 and tile_id < 30 else -0.80)
	var asset := MeshInstance3D.new()
	asset.name = "HoiAnBuilding"
	asset.mesh = QuadMesh.new()
	_set_house_size(asset, HOUSE_PIXEL_SIZE)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _house_texture(level)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.15
	asset.material_override = material
	asset.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	asset.position = footprint
	parent.add_child(asset)

	var badge := Label3D.new()
	badge.name = "CompactLevelBadge"
	badge.text = "KS" if level == HOTEL_LEVEL else str(level)
	badge.position = footprint + Vector3(0, 0.14, 0)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.font_size = 72
	badge.modulate = Color("#FFF1D0")
	badge.outline_modulate = Color("#101923")
	badge.outline_size = 14
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(badge)
	_place_house(parent, asset, badge, tile_id)
	_set_house_display(asset, badge)


static func needs_compact_houses(size_px: Vector2i, mobile: bool) -> bool:
	if size_px.x <= 0 or size_px.y <= 0:
		return false
	# Keep full artwork in normal desktop layouts. Also cover phone-sized
	# portrait windows, including browser/mobile previews without mobile flags.
	return (mobile and size_px.x < 780) or (size_px.x < 620 and size_px.x <= size_px.y)


func _set_house_size(asset: MeshInstance3D, pixel_size: float) -> void:
	var quad := asset.mesh as QuadMesh
	quad.size = HOUSE_CANVAS_PX * pixel_size
	# Texture rows increase down but 3D mesh Y increases up. Place the
	# art's bottom anchor at local (0, 0), not beneath the tile's surface.
	var center_px := HOUSE_CANVAS_PX * 0.5 - HOUSE_ANCHOR_PX
	quad.center_offset = Vector3(center_px.x, -center_px.y, 0) * pixel_size


func _set_house_display(asset: MeshInstance3D, badge: Label3D) -> void:
	var size_px := get_window().size
	var mobile := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var material := asset.material_override as StandardMaterial3D
	var compact := needs_compact_houses(size_px, mobile) or material.albedo_texture == null
	asset.visible = not compact
	badge.visible = compact
	if compact:
		var camera := get_viewport().get_camera_3d()
		var vertical_span := camera.size if is_instance_valid(camera) else 13.4
		badge.pixel_size = clampf(13.0 * vertical_span / (maxi(1, size_px.y) * badge.font_size), 0.0035, 0.014)


# Use the same placement for all four heights. Check the complete alpha
# envelope against printed labels (including near-corner neighbors), without
# moving the tile, its label, or its colored group stripe.
func _all_house_bounds() -> Rect2:
	if _art_envelope.has_area():
		return _art_envelope
	for level in range(1, HOTEL_LEVEL + 1):
		var texture := _house_texture(level)
		if texture == null:
			continue
		var image := texture.get_image()
		if image == null:
			continue
		var bounds := Rect2(image.get_used_rect())
		bounds.position -= HOUSE_ANCHOR_PX
		_art_envelope = bounds if not _art_envelope.has_area() else _art_envelope.merge(bounds)
	return _art_envelope


func _nearby_print(camera: Camera3D, tile_id: int) -> Array[Rect2]:
	var regions: Array[Rect2] = []
	for delta in range(-3, 4):
		var tile := board.get_node_or_null("Tile_%02d" % posmod(tile_id + delta, 40)) as Node3D
		if tile == null:
			continue
		for key in ["TileLabel", "TilePrice"]:
			var label := tile.get_node_or_null(key) as Label3D
			if label == null:
				continue
			var box := label.get_aabb()
			if box.size.x <= 0.0 or box.size.y <= 0.0:
				continue
			var start := camera.unproject_position(label.to_global(box.position))
			var region := Rect2(start, Vector2.ZERO)
			for x in [box.position.x, box.end.x]:
				for y in [box.position.y, box.end.y]:
					region = region.expand(camera.unproject_position(label.to_global(Vector3(x,y,0))))
			regions.append(region.grow(0.7))
	return regions


func _place_house(root: Node3D, asset: MeshInstance3D, badge: Label3D, tile_id: int) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# The orthographic board camera has fixed orientation. Align the quad
	# explicitly so renderer and placement solver use the same geometry.
	asset.global_basis = camera.global_basis.orthonormalized()
	var hull := _all_house_bounds()
	if not hull.has_area():
		return
	var labels := _nearby_print(camera, tile_id)
	var axes := Basis(Vector3.UP, root.rotation.y)
	var height := get_viewport().get_visible_rect().size.y
	var scale_to_screen := height / maxf(camera.size, 0.01)
	var inward := 1.0 if tile_id > 10 and tile_id < 30 else -1.0
	for scale_factor in [1.0, 0.90, 0.80, 0.72]:
		var size := HOUSE_PIXEL_SIZE * float(scale_factor)
		var projected := scale_to_screen * size
		for depth in [0.80, 0.88, 0.93, 0.73, 0.66]:
			for across in [0.0, -0.14, 0.14, -0.26, 0.26]:
				var point := Vector3(across, 0.014, depth * inward)
				var anchor := camera.unproject_position(board.to_global(root.position + axes * point))
				var screen := Rect2(anchor + hull.position * projected, hull.size * projected)
				var overlaps := false
				for label_rect in labels:
					if label_rect.intersects(screen):
						overlaps = true
						break
				if not overlaps:
					asset.position = point
					_set_house_size(asset, size)
					badge.position = point + Vector3(0, 0.14, 0)
					return


func _refresh_house_display() -> void:
	for row in building_models.values():
		var root := row as Node3D
		if not is_instance_valid(root):
			continue
		var asset := root.get_node_or_null("HoiAnBuilding") as MeshInstance3D
		var badge := root.get_node_or_null("CompactLevelBadge") as Label3D
		if asset != null and badge != null:
			_place_house(root, asset, badge, int(root.get_meta("house_tile", 0)))
			_set_house_display(asset, badge)


func create_vacant_land(parent: Node3D, color: Color, far_side: bool) -> void:
	var stake := Visuals.land_stake(parent, color)
	stake.position = Vector3(0, 0.005, 0.76 if far_side else -0.76)
	if far_side:
		stake.rotation_degrees.y = 180.0


func create_box(
	parent: Node3D,
	box_size: Vector3,
	box_position: Vector3,
	box_color: Color
) -> void:

	var instance := MeshInstance3D.new()

	var mesh := BoxMesh.new()

	mesh.size = box_size

	instance.mesh = mesh

	var material := StandardMaterial3D.new()

	material.albedo_color = box_color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	instance.material_override = material

	parent.add_child(instance)

	instance.position = box_position


func create_station(parent: Node3D, color: Color, far_side: bool) -> void:
	var station := Node3D.new()
	parent.add_child(station)
	station.position = Vector3(0, 0.005, 0.73 if far_side else -0.73)
	station.scale = Vector3(1.12, 1.30, 1.30)
	if far_side:
		station.rotation_degrees.y = 180.0
	var cream := Color("#FFF0D8")
	var glass := Color("#79B8D5")
	var trim := color.darkened(0.25)
	Visuals.box(station, Vector3(0.88, 0.035, 0.34), Vector3(0, 0.0175, 0), trim)
	# Passenger shelter on the left, bus on the right.
	Visuals.box(station, Vector3(0.40, 0.20, 0.23), Vector3(-0.21, 0.135, -0.015), cream)
	Visuals.box(station, Vector3(0.45, 0.055, 0.29), Vector3(-0.21, 0.2625, -0.015), color)
	for x in [-0.32, -0.10]:
		Visuals.box(station, Vector3(0.12, 0.10, 0.012), Vector3(x, 0.16, 0.106), glass)
	Visuals.box(station, Vector3(0.065, 0.14, 0.014), Vector3(-0.21, 0.105, 0.108), trim)
	Visuals.box(station, Vector3(0.36, 0.15, 0.20), Vector3(0.23, 0.145, 0.025), color)
	Visuals.box(station, Vector3(0.36, 0.035, 0.20), Vector3(0.23, 0.2375, 0.025), cream)
	for x in [0.11, 0.23, 0.35]:
		for side in [-1.0, 1.0]:
			Visuals.box(station, Vector3(0.085, 0.06, 0.012), Vector3(x, 0.18, 0.025 + side * 0.106), glass.darkened(0.2))
	Visuals.box(station, Vector3(0.012, 0.075, 0.15), Vector3(0.416, 0.18, 0.025), glass)
	for x in [0.12, 0.34]:
		var wheel := Visuals.cylinder(station, 0.045, 0.045, 0.22, Vector3(x, 0.08, 0.025), Color("#25333A"), 12)
		wheel.rotation_degrees.x = 90.0


func create_utility(parent: Node3D, color: Color, far_side: bool, electricity: bool) -> void:
	var model := Node3D.new()
	parent.add_child(model)
	model.position = Vector3(0, 0.005, 0.73 if far_side else -0.73)
	model.scale = Vector3(1.12, 1.30, 1.30)
	if far_side:
		model.rotation_degrees.y = 180.0
	var cream := Color("#FFF0D8")
	var glass := Color("#79B8D5")
	var trim := color.darkened(0.25)
	Visuals.box(model, Vector3(0.88, 0.035, 0.34), Vector3(0, 0.0175, 0), trim)
	Visuals.box(model, Vector3(0.39, 0.21, 0.24), Vector3(-0.22, 0.14, 0), cream)
	Visuals.box(model, Vector3(0.43, 0.05, 0.29), Vector3(-0.22, 0.27, 0), color)
	for x in [-0.32, -0.12]:
		Visuals.box(model, Vector3(0.11, 0.09, 0.012), Vector3(x, 0.17, 0.126), glass)
	if electricity:
		# Transformer bank with two insulated terminals.
		Visuals.box(model, Vector3(0.34, 0.18, 0.24), Vector3(0.23, 0.125, 0), color)
		for x in [0.12, 0.23, 0.34]:
			Visuals.box(model, Vector3(0.025, 0.14, 0.018), Vector3(x, 0.13, 0.127), trim)
		for x in [0.13, 0.33]:
			Visuals.cylinder(model, 0.035, 0.045, 0.18, Vector3(x, 0.305, 0), Color("#AABBC3"), 12)
			for y in [0.26, 0.31, 0.36]:
				Visuals.cylinder(model, 0.055, 0.055, 0.022, Vector3(x, y, 0), cream, 12)
		# Yellow warning symbol on the front of the building.
		var bolt := Visuals.box(model, Vector3(0.035, 0.085, 0.015), Vector3(-0.22, 0.16, 0.13), Color("#FBC02D"))
		bolt.rotation_degrees.z = -25.0
	else:
		# Raised cylindrical water tank with four supports.
		for x in [0.12, 0.34]:
			for z in [-0.085, 0.085]:
				Visuals.box(model, Vector3(0.035, 0.24, 0.035), Vector3(x, 0.155, z), cream)
		Visuals.cylinder(model, 0.135, 0.135, 0.19, Vector3(0.23, 0.36, 0), color, 20)
		Visuals.cylinder(model, 0.12, 0.145, 0.045, Vector3(0.23, 0.4775, 0), trim, 20)
		Visuals.cylinder(model, 0.14, 0.14, 0.035, Vector3(0.23, 0.29, 0), glass, 20)
		Visuals.cylinder(model, 0.025, 0.025, 0.22, Vector3(0.23, 0.145, 0), glass, 12)
