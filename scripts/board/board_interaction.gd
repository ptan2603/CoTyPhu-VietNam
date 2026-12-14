
extends Node

signal tile_selected(tile_id: int)
signal selection_cleared

@onready var camera: Camera3D = $"../Camera3D"

@onready var tile_info_panel = $"../UI/TileInfoPanel"

var selected_tile_id: int = -1
var selected_tile: MeshInstance3D = null

var original_material: Material = null
var highlight_material: StandardMaterial3D

var pending_click: bool = false
var click_position: Vector2


func _ready() -> void:
	highlight_material = StandardMaterial3D.new()

	highlight_material.albedo_color = Color("#FFF3A0")

	highlight_material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

# Ket noi Signal voi bang thong tin
	tile_selected.connect(
		tile_info_panel.show_tile
	)

	selection_cleared.connect(
		tile_info_panel.hide
	)

	tile_info_panel.close_button.pressed.connect(
		clear_selection
	)

	print("[BoardInteraction] Ready")


func _input(event: InputEvent) -> void:
	if get_tree().has_meta("local_menu_open") or $"../UI/BuildingPanel".visible:
		return
	if event is InputEventMouseButton:

		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:

				click_position = event.position
				pending_click = true

				print(
					"[Input] Left click: ",
					click_position
				)


func _physics_process(_delta: float) -> void:
	if pending_click:
		if $"../UI/BuildingPanel".visible:
			pending_click = false
			return
		pending_click = false

		select_tile_at_mouse(click_position)


func select_tile_at_mouse(
	mouse_position: Vector2
) -> void:

	var ray_origin: Vector3 = \
		camera.project_ray_origin(mouse_position)

	var ray_direction: Vector3 = \
		camera.project_ray_normal(mouse_position)

	var ray_end: Vector3 = \
		ray_origin + ray_direction * 100.0

	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end
	)

	query.collision_mask = 2
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var space_state := \
		camera.get_world_3d().direct_space_state

	var result: Dictionary = \
		space_state.intersect_ray(query)

	if result.is_empty():
		print("[Raycast] No tile found")

		clear_selection()
		return

	var collider = result.get("collider")

	if collider == null:
		print("[Raycast] Collider is null")
		return

	print("[Raycast] Hit: ", collider.name)

	if not collider.has_meta("tile_id"):
		print("[Raycast] Missing tile_id")
		return

	var tile_id: int = int(
		collider.get_meta("tile_id")
	)

	var tile := collider.get_parent() as MeshInstance3D

	if tile == null:
		print("[Raycast] Invalid tile parent")
		return

	highlight_tile(tile, tile_id)


func highlight_tile(
	tile: MeshInstance3D,
	tile_id: int
) -> void:

	restore_tile_material()

	selected_tile = tile
	selected_tile_id = tile_id

	original_material = tile.material_override

	tile.material_override = highlight_material

	var data: Dictionary = \
		BoardDataManager.get_tile(tile_id)

	print(
		"[Selected] Tile: ",
		tile_id,
		" - ",
		data.get("name", "")
	)

	tile_selected.emit(tile_id)


func restore_tile_material() -> void:
	if is_instance_valid(selected_tile):
		selected_tile.material_override = original_material

	selected_tile = null
	selected_tile_id = -1
	original_material = null


func clear_selection() -> void:
	restore_tile_material()
	selection_cleared.emit()
