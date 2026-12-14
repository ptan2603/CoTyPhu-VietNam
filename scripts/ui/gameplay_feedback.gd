extends CanvasLayer

var game: Node
var balances: Dictionary = {}
var bankrupt: Dictionary = {}
var jailed: Dictionary = {}
const EFFECT_SOUNDS = {"Lễ hội": "festival", "Cúp điện": "power_outage", "Mưa bão": "storm", "Bảo vệ": "shield"}
var owners: Dictionary = {}
var levels: Dictionary = {}
var effects: Dictionary = {}
var turn_key: String = ""
var finished: bool = false
var stack: VBoxContainer
var elapsed: float = 0.0

func setup(source: Node) -> void:
	game = source
	layer = 20
	stack = VBoxContainer.new()
	add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	stack.offset_left = -240
	stack.offset_right = 240
	stack.offset_top = 12
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 4)
	observe(true)

func _process(delta: float) -> void:
	if not is_instance_valid(game) or finished:
		return
	elapsed += delta
	if elapsed >= 0.1:
		elapsed = 0.0
		observe(false)

func notice(message: String, color: Color) -> void:
	if not is_instance_valid(stack):
		return
	while stack.get_child_count() >= 4:
		var old: Node = stack.get_child(0)
		stack.remove_child(old)
		old.queue_free()
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("14252e"))
	label.add_theme_constant_override("outline_size", 12)
	stack.add_child(label)
	var tween := label.create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.35)
	tween.tween_callback(label.queue_free)

func money_popup(id: int, amount: int) -> void:
	if id >= game.player_manager.tokens.size():
		return
	var token: Node3D = game.player_manager.tokens[id]
	if not is_instance_valid(token):
		return
	var label := Label3D.new()
	label.text = ("+" if amount > 0 else "-") + "$" + str(absi(amount))
	label.modulate = Color("a5d6a7") if amount > 0 else Color("ff8a80")
	label.outline_modulate = Color("14252e")
	label.outline_size = 8
	label.font_size = 48
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	game.add_child(label)
	label.global_position = token.global_position + Vector3.UP * 0.65
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.65, 1.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_delay(0.65)
	tween.chain().tween_callback(label.queue_free)

func observe(initial: bool) -> void:
	var gained := false
	var lost := false
	var built := false
	var special_sounds: Dictionary = {}
	for id in range(game.player_manager.get_player_count()):
		var p: PlayerData = game.player_manager.get_player(id)
		var change: int = p.money - int(balances.get(id, p.money))
		if not initial and change != 0:
			money_popup(id, change)
			gained = gained or change > 0
			lost = lost or change < 0
		if not initial and p.is_in_jail and not bool(jailed.get(id, false)):
			special_sounds["jail"] = true
		jailed[id] = p.is_in_jail
		if not initial and p.is_bankrupt and not bool(bankrupt.get(id, false)):
			special_sounds["bankruptcy"] = true
			notice(p.player_name + " — PHÁ SẢN", Color("ff8a80"))
		balances[id] = p.money
		bankrupt[id] = p.is_bankrupt
	for tile in range(40):
		var owner: int = game.property_manager.get_owner_id(tile)
		var level: int = game.building_manager.get_level(tile)
		var old_owner: int = int(owners.get(tile, owner))
		var old_level: int = int(levels.get(tile, level))
		var name_text: String = str(BoardDataManager.get_tile(tile).get("name", ""))
		if not initial:
			if owner != old_owner and owner >= 0:
				if old_owner < 0 and level > 0:
					built = true
				var p: PlayerData = game.player_manager.get_player(owner)
				notice(p.player_name + (" nhận " if old_owner >= 0 else " sở hữu ") + name_text, Color("e8d39c"))
			elif owner >= 0 and level > old_level:
				built = true
				notice(name_text + " — " + game.building_manager.get_level_text(tile), Color("a5d6a7"))
			elif old_owner >= 0 and owner < 0:
				notice(name_text + " — trả về ngân hàng", Color("ffcc80"))
		owners[tile] = owner
		levels[tile] = level
		var e: Node = game.property_effects
		var flags: Array[String] = []
		if e.festival_tile == tile:
			flags.append("Lễ hội")
		if e.outages.has(tile):
			flags.append("Cúp điện")
		if e.storms.has(tile):
			flags.append("Mưa bão")
		if e.shields.has(tile):
			flags.append("Bảo vệ")
		var previous: Array = effects.get(tile, [])
		if not initial:
			for flag in flags:
				if not previous.has(flag):
					special_sounds[EFFECT_SOUNDS[flag]] = true
					notice(name_text + " — " + flag, Color("90caf9"))
		effects[tile] = flags
	for sound_key in special_sounds:
		AudioManager.play_sfx(str(sound_key))
	if gained:
		AudioManager.play_sfx("money_gain")
	if lost:
		AudioManager.play_sfx("money_loss")
	if built:
		AudioManager.play_sfx("building")
	var active: PlayerData = game.player_manager.get_active_player()
	if active != null:
		var key: String = str(game.turn_manager.turn_number) + ":" + str(active.player_id)
		if not initial and key != turn_key and game.turn_manager.current_state != TurnManager.TurnState.GAME_OVER:
			AudioManager.play_sfx("turn_change")
			notice("Đến lượt " + active.player_name, Color("e8d39c"))
		turn_key = key

func victory(rows: Array[Dictionary]) -> void:
	if finished:
		return
	observe(false)
	finished = true
	AudioManager.duck_music()
	var names: PackedStringArray = []
	for row in rows:
		if int(row.get("rank", 0)) == 1 and not bool(row.get("bankrupt", false)):
			names.append(str(row.get("name", "")))
	if not names.is_empty():
		AudioManager.play_sfx("victory")
		notice("CHIẾN THẮNG — " + ", ".join(names), Color("ffe082"))
