extends CanvasLayer

const UI = preload("res://scripts/ui/ui_theme.gd")

var game: Node
var fx := preload("res://scripts/pho_hoi/board_fx.gd").new()
var balances: Dictionary = {}
var bankrupt: Dictionary = {}
var jailed: Dictionary = {}
const SITE_SOUNDS := {
	"festival": "festival", "cancel_festival": "lanterns_out",
	"power_outage": "power_outage", "emergency_repair": "grid_repair",
	"storm": "river_storm", "earthquake": "quake", "protect_property": "shield",
	"shield_block": "shield_block"
}
var warning_seat := -1
var owners: Dictionary = {}
var levels: Dictionary = {}
var _seen_owners: Dictionary = {}
var _seen_levels: Dictionary = {}
var completed_color_groups: Dictionary = {}
var color_group_tiles: Dictionary = {}
var turn_key: String = ""
var observed_turn: int = 0
var transition_banner: PanelContainer
var banner_priority := 0
var finished: bool = false
var stack: VBoxContainer
var elapsed: float = 0.0

func setup(source: Node) -> void:
	game = source
	game.add_child(fx)
	game.building_manager.site_animated.connect(fx.construction)
	layer = 20
	stack = VBoxContainer.new()
	add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	stack.offset_left = -240
	stack.offset_right = 240
	stack.offset_top = 100
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 4)
	for tile in range(40):
		var data: Dictionary = BoardDataManager.get_tile(tile)
		if data.get("type") != "property":
			continue
		var key := str(data.get("group", ""))
		if key.is_empty():
			continue
		if not color_group_tiles.has(key):
			color_group_tiles[key] = []
		color_group_tiles[key].append(tile)
	observe(true)

func _process(delta: float) -> void:
	if not is_instance_valid(game):
		return
	stack.visible = not game.pause_menu.visible and not game.is_opening_draw()
	if is_instance_valid(transition_banner):
		transition_banner.visible = stack.visible and not game.game_over_panel.visible
	if finished:
		return
	elapsed += delta
	if elapsed >= 0.1:
		elapsed = 0.0
		observe(false)

# Important results remain readable as short notices; routine prompts already
# appear on the action button, in the active-seat card, or in the decision UI.
func turn_notice(message: String) -> void:
	var text := message.strip_edges()
	if text.is_empty() or finished or game.is_offline_bot_turn() or game.turn_manager.current_state == TurnManager.TurnState.GAME_OVER:
		return
	for prefix in ["Chờ ", "Online - Chờ ", "Online Day ", "Đang tung ", "Đang di chuyển", "Quân cờ đang di chuyển",
		"Đang xử lý ", "Có thể kết thúc lượt", "Đến lượt ", "Đích đến:", "Đã mua tài sản", "Đã nâng cấp thành"]:
		if text.begins_with(prefix):
			return
	notice(text, UI.NIGHT_TEXT, 2.5)

func notice(message: String, color: Color, hold: float = 1.5) -> void:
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
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", color)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 12, Color.TRANSPARENT, 8))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(chip)
	chip.add_child(label)
	chip.modulate.a = 0.0
	var tween := chip.create_tween()
	tween.tween_property(chip, "modulate:a", 1.0, 0.12)
	tween.tween_interval(hold)
	tween.tween_property(chip, "modulate:a", 0.0, 0.35)
	tween.tween_callback(chip.queue_free)

func match_banner(title: String, detail: String, tint: Color, priority: int) -> void:
	if is_instance_valid(transition_banner):
		if banner_priority > priority:
			return
		transition_banner.hide()
		transition_banner.queue_free()
	var banner := PanelContainer.new()
	banner.name = "MatchTransitionBanner"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_BG, 16, tint, 12))
	add_child(banner)
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.offset_left = -240
	banner.offset_right = 240
	banner.offset_top = -92
	banner.offset_bottom = -16
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(content)
	for i in range(2):
		var label := Label.new()
		label.text = title if i == 0 else detail
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 29 if i == 0 else 18)
		label.add_theme_color_override("font_color", tint if i == 0 else UI.NIGHT_TEXT)
		content.add_child(label)
	transition_banner = banner
	banner_priority = priority
	banner.modulate.a = 0.0
	var pulse := banner.create_tween()
	pulse.tween_property(banner, "modulate:a", 1.0, 0.10)
	pulse.tween_interval(1.8 if priority > 1 else 1.10)
	pulse.tween_property(banner, "modulate:a", 0.0, 0.22)
	pulse.tween_callback(banner.queue_free)

func payment(payer: int, recipient: int, amount: int) -> void:
	var tokens: Array = game.player_manager.tokens
	if payer == recipient or mini(payer, recipient) < 0 or maxi(payer, recipient) >= tokens.size() or amount <= 0:
		return
	var hand := Vector3.UP * 0.43
	fx.coins(tokens[payer].global_position + hand, tokens[recipient].global_position + hand, amount)

func money_popup(id: int, amount: int, anchor: Variant = null) -> void:
	if id >= game.player_manager.tokens.size():
		return
	var token: Node3D = game.player_manager.tokens[id]
	if not is_instance_valid(token):
		return
	if token.visible:
		var actor = game.player_manager.tokens[id].actor
		actor.react(actor.GAIN if amount > 0 else actor.LOSS)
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
	label.global_position = (anchor if anchor is Vector3 else token.global_position) + Vector3.UP * (0.85 if anchor is Vector3 else 1.24)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.65, 1.1)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_delay(0.65)
	tween.chain().tween_callback(label.queue_free)

func start_reward_popup(id: int, amount: int, new_balance: int = -1) -> void:
	# Consume this observed delta so the periodic balance watcher does not
	# show the same START reward again at the pawn's later position.
	if new_balance >= 0:
		reconcile_start_reward(id, new_balance)
	money_popup(id, amount, game.board.to_global(game.board.get_tile_position(0)))
	AudioManager.play_sfx("money_gain")


func reconcile_start_reward(id: int, baseline: int) -> void:
	balances[id] = baseline


func property_flash(tile: int, message: String, color: Color) -> void:
	var root := Node3D.new()
	game.add_child(root)
	root.global_position = game.board.to_global(game.board.get_tile_position(tile)) + Vector3.UP * 0.08
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.42
	mesh.outer_radius = 0.49
	ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var label := Label3D.new()
	label.text = message
	label.font_size = 56
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = color
	label.outline_size = 12
	label.outline_modulate = Color("14252e")
	label.position.y = 0.65
	root.add_child(label)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(1.8, 1.0, 1.8), 0.8)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.8)
	tween.tween_property(label, "position:y", 1.25, 1.2)
	tween.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.85)
	tween.chain().tween_callback(root.queue_free)

func site_event(tile_id: int, action: String) -> void:
	if finished or tile_id < 0 or tile_id >= 40 or not SITE_SOUNDS.has(action):
		return
	game.property_effects.play_site_event(tile_id, action)
	AudioManager.play_sfx(SITE_SOUNDS[action])
	if action == "festival":
		property_flash(tile_id, "LỄ HỘI x%s" % str(game.property_effects.festival_multiplier), Color("ffe082"))

func _local_seat(id: int) -> bool:
	if NetworkManager.match_started:
		return id == int(NetworkManager.match_seats.get(multiplayer.get_unique_id(), -1))
	return not game.player_manager.offline_bot_seats.has(id)

func _debt_cue(initial: bool) -> void:
	var seat: int = game.property_manager.debt_player_id
	if seat >= 0 and (not _local_seat(seat) or game.player_manager.get_player(seat).money >= game.property_manager.debt_amount):
		seat = -1
	if seat == warning_seat:
		return
	warning_seat = seat
	AudioManager.stop_cue("debt_warning")
	if not initial and seat >= 0:
		AudioManager.play_sfx("debt_warning")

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
			var token = game.player_manager.tokens[id]
			token.actor.react(token.actor.JAILED)
			fx.jail(token)
		jailed[id] = p.is_in_jail
		if not initial and p.is_bankrupt and not bool(bankrupt.get(id, false)):
			special_sounds["bankruptcy"] = true
			notice(p.player_name + " — PHÁ SẢN", Color("ff8a80"))
		balances[id] = p.money
		bankrupt[id] = p.is_bankrupt
	var ownership_changed: bool = initial or _seen_owners != game.property_manager.property_owners
	if ownership_changed or _seen_levels != game.building_manager.building_levels:
		_seen_owners = game.property_manager.property_owners.duplicate()
		_seen_levels = game.building_manager.building_levels.duplicate()
		for tile in range(40):
			var owner: int = game.property_manager.get_owner_id(tile)
			var level: int = game.building_manager.get_level(tile)
			var old_owner: int = int(owners.get(tile, owner))
			var old_level: int = int(levels.get(tile, level))
			var name_text: String = str(BoardDataManager.get_tile(tile).get("name", ""))
			if not initial:
				if owner != old_owner and owner >= 0:
					if old_owner < 0:
						built = built or level > 0
						property_flash(tile, "ĐÃ MUA", Color("ffe082"))
					var p: PlayerData = game.player_manager.get_player(owner)
					notice(p.player_name + (" nhận " if old_owner >= 0 else " sở hữu ") + name_text, Color("e8d39c"))
				elif owner >= 0 and level > old_level:
					built = true
					property_flash(tile, "NÂNG CẤP", Color("a5d6a7"))
					notice(name_text + " — " + game.building_manager.get_level_text(tile), Color("a5d6a7"))
				elif old_owner >= 0 and owner < 0:
					notice(name_text + " — trả về ngân hàng", Color("ffcc80"))
			owners[tile] = owner
			levels[tile] = level
	_debt_cue(initial)
	if ownership_changed:
		_refresh_color_bonus(initial)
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
		if not initial and key != turn_key and game.turn_manager.current_state != TurnManager.TurnState.GAME_OVER and not game.is_opening_draw():
			AudioManager.play_sfx("turn_change")
			if observed_turn > 0 and game.turn_manager.turn_number == observed_turn + 1:
				match_banner("KẾT THÚC LƯỢT", "Đến lượt " + active.player_name, UI.NIGHT_MINT, 1)
		turn_key = key
		observed_turn = game.turn_manager.turn_number

func victory(rows: Array[Dictionary]) -> void:
	if finished:
		return
	observe(false)
	finished = true
	AudioManager.duck_music()
	AudioManager.stop_cue("debt_warning")
	var won_here := false
	var names: PackedStringArray = []
	for row in rows:
		if int(row.get("rank", 0)) == 1 and not bool(row.get("bankrupt", false)):
			names.append(str(row.get("name", "")))
			var seat := int(row.get("id", -1))
			if seat >= 0 and seat < game.player_manager.tokens.size():
				won_here = won_here or _local_seat(seat)
				game.player_manager.tokens[seat].actor.gesture(true, 6.0)
	if not names.is_empty():
		var fireworks := preload("res://scripts/pho_hoi/fireworks.gd").new()
		fireworks.name = "VictoryFireworks"
		add_child(fireworks)
		AudioManager.play_sfx("victory" if won_here else "match_loss")
		notice("CHIẾN THẮNG — " + ", ".join(names), Color("ffe082"))

func _refresh_color_bonus(initial: bool) -> void:
	for key in color_group_tiles:
		var tiles: Array = color_group_tiles[key]
		var first: int = tiles[0]
		var owner: int = game.property_manager.get_owner_id(first)
		var complete: bool = owner >= 0 and game.property_manager.has_color_bonus(owner, first)
		var previous: int = completed_color_groups.get(key, -1)
		if not initial and previous == (owner if complete else -1):
			continue
		if complete:
			completed_color_groups[key] = owner
		else:
			completed_color_groups.erase(key)
		# The number printed on every related tile is the actual computed rent.
		for tile in tiles:
			game.property_effects._refresh(tile)
			var slab := game.board.get_node("Tile_%02d" % tile) as Node3D
			var rim := slab.get_node_or_null("DistrictRim")
			if rim != null:
				slab.remove_child(rim)
				rim.queue_free()
			if complete:
				var tint: Color = game.board.GROUP_INLAYS.get(key, Color("#D49742"))
				game.board.add_tile_outline(tile, "DistrictRim", tint.lerp(Color.WHITE, 0.12), 0.016)
		if not initial and complete:
			AudioManager.play_sfx("district")
			for tile in tiles:
				_play_group_glow(tile)
			var player: PlayerData = game.player_manager.get_player(owner)
			var caption := player.player_name + " • Tiền thuê đã nhân đôi" if player != null else "Tiền thuê đã nhân đôi"
			match_banner("HOÀN THÀNH NHÓM MÀU", caption, Color("#F4BA62"), 2)

func sync_color_groups() -> void:
	# Seed the presentation state on loads or reconnect, without replaying a celebration.
	completed_color_groups.clear()
	fx.clear()
	game.property_effects.clear_bursts()
	observe(true)

func _play_group_glow(tile_id: int) -> void:
	var tile := game.board.get_node_or_null("Tile_%02d" % tile_id) as MeshInstance3D
	if tile == null or not tile.mesh is BoxMesh:
		return
	var light_ring := Node3D.new()
	light_ring.name = "ColorGroupGlow"
	tile.add_child(light_ring)
	var size := (tile.mesh as BoxMesh).size
	var core := _glow_material(Color("#FFC86D"), false)
	var halo := _glow_material(Color("#ECA63C"), true)
	_add_glow_edges(light_ring, size, 0.085, 0.093, 0.020, halo)
	_add_glow_edges(light_ring, size, 0.036, 0.083, 0.023, core)
	var motion := light_ring.create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	motion.tween_property(core, "albedo_color:a", 0.96, 0.23)
	motion.tween_property(halo, "albedo_color:a", 0.43, 0.23)
	motion.chain().tween_interval(0.88)
	motion.chain().tween_property(core, "albedo_color:a", 0.0, 0.60)
	motion.parallel().tween_property(halo, "albedo_color:a", 0.0, 0.60)
	motion.chain().tween_callback(light_ring.queue_free)

func _glow_material(tone: Color, additive: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tone.a = 0.0
	material.albedo_color = tone
	return material

func _add_glow_edges(parent: Node3D, tile_size: Vector3, thickness: float, inset: float, lift: float, material: Material) -> void:
	var width := tile_size.x - inset * 2.0
	var length := tile_size.z - inset * 2.0
	for i in range(4):
		var edge := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(width, thickness) if i < 2 else Vector2(thickness, length - thickness * 2.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		edge.position = Vector3(0.0 if i < 2 else side * (width - thickness) * 0.5, tile_size.y * 0.5 + lift,
			side * (length - thickness) * 0.5 if i < 2 else 0.0)
		edge.mesh = plane
		edge.material_override = material
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(edge)
