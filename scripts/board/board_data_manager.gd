
extends Node

const DATA_PATH: String = "res://data/board_data.json"

const Atlas=preload("res://scripts/board/destinations.gd")
var original_names:Array[String]=[]
var city:=0
var board_data: Dictionary = {}
var tiles: Array = []


func _ready() -> void:
	load_board_data()


func load_board_data() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Board data file not found")
		return

	var file := FileAccess.open(
		DATA_PATH,
		FileAccess.READ
	)

	if file == null:
		push_error("Cannot open board data")
		return

	var json := JSON.new()
	var result := json.parse(file.get_as_text())

	file.close()

	if result != OK:
		push_error(
			"JSON error: " + json.get_error_message()
		)
		return

	if not json.data is Dictionary:
		push_error("Invalid board data format")
		return

	board_data = json.data

	var raw_tiles = board_data.get("tiles", [])

	if not raw_tiles is Array:
		push_error("Invalid tiles format")
		return

	if raw_tiles.size() != 40:
		push_error("Board must contain 40 tiles")
		return

	for i in range(raw_tiles.size()):
		if not raw_tiles[i] is Dictionary:
			push_error("Invalid tile: " + str(i))
			return

		if int(raw_tiles[i].get("id", -1)) != i:
			push_error("Invalid tile ID: " + str(i))
			return

	tiles = raw_tiles
	original_names.clear()
	for tile in tiles: original_names.append(tile.name)
	select_city(city)

	print_verbose("Board data loaded successfully")
	print_verbose("Total tiles: ", tiles.size())


func select_city(index:int)->void:
	city=index if index>=0 and index<Atlas.NAMES.size() else 0
	for id in tiles.size():
		tiles[id].name=Atlas.location(city,id,original_names[id])

func get_tile(tile_id: int) -> Dictionary:
	if tile_id < 0 or tile_id >= tiles.size():
		return {}

	return tiles[tile_id]


func get_tile_count() -> int:
	return tiles.size()


func get_start_money() -> int:
	return int(board_data.get("start_money", 1500))


func get_pass_start_reward() -> int:
	return int(
		board_data.get("pass_start_reward", 200)
	)
