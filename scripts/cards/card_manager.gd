
class_name CardManager
extends Node
const Rules = preload("res://scripts/core/match_rules.gd")

signal card_drawn(deck_type: String, card: Dictionary)

const CHANCE_PATH: String = \
	"res://data/cards/chance_cards.json"

const FORTUNE_PATH: String = \
	"res://data/cards/fortune_cards.json"

var chance_cards: Array[Dictionary] = []
var fortune_cards: Array[Dictionary] = []

var chance_deck: Array[Dictionary] = []
var fortune_deck: Array[Dictionary] = []


func _ready() -> void:
	initialize_decks()


func initialize_decks() -> void:
	chance_cards = load_cards(CHANCE_PATH)
	fortune_cards = load_cards(FORTUNE_PATH)
	for pool in [chance_cards,fortune_cards]:
		for i in range(pool.size()-1,-1,-1):
			var action := str(pool[i].get("action",""))
			if action=="move_to" and int(pool[i].get("target",0)) in [11,15,39] and BoardDataManager.city!=0:
				var tile:=BoardDataManager.get_tile(int(pool[i].target))
				pool[i].title=("Chuyến xe đến " if tile.type=="station" else "Tham quan ")+str(tile.name).trim_prefix("Bến xe ")
				pool[i].description="Tiến đến %s."%tile.name
			if not Rules.card_allowed(action):
				pool.remove_at(i)
			elif action=="festival":
				pool[i]["description"]="Chọn tài sản của bạn, trừ bến xe. Tiền thuê từ ×3 đến ×%d khi tổ chức lại. Chọn ô khác sẽ chuyển lễ hội."%Rules.active.cap

	refill_deck("chance")
	refill_deck("fortune")

	print_verbose(
		"[CardManager] Chance cards: ",
		chance_cards.size()
	)

	print_verbose(
		"[CardManager] Fortune cards: ",
		fortune_cards.size()
	)


func load_cards(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []

	if not FileAccess.file_exists(path):
		push_error("Card file not found: " + path)
		return result

	var file := FileAccess.open(
		path,
		FileAccess.READ
	)

	if file == null:
		push_error("Cannot open card file: " + path)
		return result

	var json := JSON.new()

	var parse_error := json.parse(
		file.get_as_text()
	)

	file.close()

	if parse_error != OK:
		push_error(
			"Invalid JSON: " + path
		)
		return result

	var data = json.data

	if not data is Dictionary:
		push_error("Invalid card data: " + path)
		return result

	var cards = data.get("cards", [])

	if not cards is Array:
		push_error("Invalid cards array: " + path)
		return result

	for card in cards:
		if card is Dictionary:
			result.append(card)

	return result


func refill_deck(deck_type: String) -> void:
	match deck_type:
		"chance":
			chance_deck.clear()
			chance_deck.append_array(chance_cards)
			chance_deck.shuffle()

		"fortune":
			fortune_deck.clear()
			fortune_deck.append_array(fortune_cards)
			fortune_deck.shuffle()


func draw_card(deck_type: String) -> Dictionary:
	var card: Dictionary = {}

	match deck_type:
		"chance":
			if chance_deck.is_empty():
				refill_deck("chance")

			if not chance_deck.is_empty():
				card = chance_deck.pop_back()

		"fortune":
			if fortune_deck.is_empty():
				refill_deck("fortune")

			if not fortune_deck.is_empty():
				card = fortune_deck.pop_back()

		_:
			push_error(
				"Unknown deck: " + deck_type
			)
			return {}

	if not card.is_empty():
		print_verbose(
			"[CardManager] ",
			deck_type,
			": ",
			card.get("title", "")
		)

		card_drawn.emit(
			deck_type,
			card
		)

	return card.duplicate(true)


func get_remaining_cards(deck_type: String) -> int:
	match deck_type:
		"chance":
			return chance_deck.size()

		"fortune":
			return fortune_deck.size()

	return 0
