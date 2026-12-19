
class_name PlayerData
extends RefCounted

signal data_changed

var player_id: int = 0
var player_name: String = ""
var character_id: int = 0
var classic_estate := false
var estate_id: int:
	get: return -1 if classic_estate else character_id
var player_color: Color = Color.WHITE

var money: int = 1500
var taxable_income: int = 0
var tile_position: int = 0

var property_purchase_count: int = 0

var owned_properties: Array[int] = []

var is_in_jail: bool = false
var jail_turns: int = 0
var jail_free_cards: int = 0

var is_bankrupt: bool = false
var stats: Dictionary = {
 "money_earned": 0, "money_spent": 0, "rent_received": 0,
 "rent_paid": 0, "tax_paid": 0, "jail_fees": 0, "visit_fees": 0,
 "jail_entries": 0, "chance_cards": 0, "fortune_cards": 0,
 "festivals": 0, "liquidated": 0, "dice_rolls": 0, "doubles": 0,
 "bankruptcy_round": 0, "bankruptcy_turn": 0
}

func record_stat(key: String, amount: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + amount



func _init(
	id: int = 0,
	p_name: String = "",
	p_color: Color = Color.WHITE,
	starting_money: int = 1500
) -> void:

	player_id = id
	player_name = p_name
	player_color = p_color
	money = starting_money


func add_money(amount: int, count_as_income: bool = true) -> void:
	if amount <= 0:
		return

	money += amount
	if count_as_income:
		taxable_income += amount
	record_stat("money_earned", amount)

	data_changed.emit()


func remove_money(amount: int) -> bool:
	if amount <= 0:
		return false

	if money < amount:
		return false

	money -= amount
	record_stat("money_spent", amount)

	data_changed.emit()

	return true


func can_afford(amount: int) -> bool:
	return amount >= 0 and money >= amount


func add_property(tile_id: int) -> void:
	if tile_id < 0 or tile_id >= 40:
		return

	if not owned_properties.has(tile_id):
		owned_properties.append(tile_id)

		data_changed.emit()


func remove_property(tile_id: int) -> void:
	if owned_properties.has(tile_id):
		owned_properties.erase(tile_id)

		data_changed.emit()


func set_tile_position(new_position: int) -> void:
	tile_position = posmod(new_position, 40)

	data_changed.emit()


func get_property_count() -> int:
	return owned_properties.size()


func to_dictionary() -> Dictionary:
	return {
		"player_id": player_id,
		"player_name": player_name,
		"player_color": player_color.to_html(),
		"money": money,
		"taxable_income": taxable_income,
		"tile_position": tile_position,
		"property_purchase_count": property_purchase_count,
		"owned_properties": owned_properties.duplicate(),
		"is_in_jail": is_in_jail,
		"jail_turns": jail_turns,
		"jail_free_cards": jail_free_cards,
		"stats": stats.duplicate(true),
		"is_bankrupt": is_bankrupt
	}


func add_jail_free_card() -> void:
	jail_free_cards += 1
	data_changed.emit()


func use_jail_free_card() -> bool:
	if jail_free_cards <= 0:
		return false

	jail_free_cards -= 1
	data_changed.emit()

	return true
