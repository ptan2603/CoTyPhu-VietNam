class_name PropertyPanel
extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")

signal decision_made(level: int)

var decision_pending: bool = false
var current_player: PlayerData
var properties: PropertyManager
var current_tile: int = -1
var heading: Label
var track: GridContainer
var details: Label
var summary: Label
var buy_button: Button
var skip_button: Button
var stake: TextureRect
var heading_action: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.07, 0.76)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer_scroll := ScrollContainer.new()
	add_child(outer_scroll)
	outer_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer_scroll.follow_focus = true
	outer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_scroll.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 540
	panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 15, Color("#927244"), 4))
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	heading_action = _stage_caption("MUA TÀI SẢN", 15, Color("#D8B477"))
	content.add_child(heading_action)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 27)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", UI.NIGHT_TEXT)
	content.add_child(heading)
	track = construction_track(content)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 12)
	content.add_child(info)
	details = Label.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(details)
	stake = TextureRect.new()
	stake.custom_minimum_size = Vector2(114, 110)
	stake.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stake.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	info.add_child(stake)
	summary = Label.new()
	summary.add_theme_color_override("font_color", UI.NIGHT_MINT)
	content.add_child(summary)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	buy_button = Button.new()
	buy_button.text = "Xác nhận mua"
	buy_button.custom_minimum_size.y = 40
	buy_button.pressed.connect(_buy)
	buy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(buy_button)
	UI.night_action(buy_button)
	skip_button = Button.new()
	skip_button.text = "Bỏ qua"
	skip_button.custom_minimum_size.y = 36
	skip_button.pressed.connect(_finish.bind(-1))
	skip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(skip_button)
	hide()

func show_property(tile: Dictionary, player: PlayerData, manager: PropertyManager) -> void:
	current_player = player
	properties = manager
	current_tile = player.tile_position
	heading.text = str(tile.get("name", ""))
	var kind := str(tile.get("type", ""))
	var style := Catalog.estate_id(player.estate_id,Catalog.building_id(kind,current_tile,0))
	heading_action.text = "MUA TÀI SẢN" + ("    •    " + Catalog.ESTATE_NAMES[style] if style>=0 else "")
	stake.visible = kind in ["station", "utility"]
	stake.texture = Catalog.estate_card(player.estate_id,Catalog.building_id(kind, current_tile, 0))
	var price: int = properties.get_price(current_tile)
	var rent: int = properties.get_rent_at_level(current_tile, 0)
	if kind in ["station", "utility"]:
		rent = properties.get_prospective_rent(current_tile, player.player_id)
	details.text = "Giá mua: $%d\nTiền thuê: $%d\nTiền mặt: $%d" % [price, rent, player.money]
	if kind == "property":
		details.text += "\nChỉ mua đất. Xây nhà khi quay lại và dừng trên ô của bạn."
	buy_button.text = ("Mua đất" if kind == "property" else "Mua tài sản") + " • $%d" % price
	buy_button.disabled = not properties.can_buy(player.player_id, current_tile, 0)
	track.visible = kind == "property"
	if track.visible:
		show_stages(track, -1, price, 0 if not buy_button.disabled else -1, -1, player.estate_id)
	summary.text = "Sau khi mua: $%d" % (player.money - price) if not buy_button.disabled else "Chưa đủ điều kiện mua."
	decision_pending = true
	show()


func _buy() -> void:
	if not buy_button.disabled:
		_finish(0)


func _finish(level: int) -> void:
	if not decision_pending:
		return
	decision_pending = false
	hide()
	decision_made.emit(level)


# Shared construction track: a glance at the current and reachable stages,
# without turning the preview cards into extra purchase controls.
static func construction_track(parent: BoxContainer) -> GridContainer:
	var track := GridContainer.new()
	track.columns = 5
	track.add_theme_constant_override("h_separation", 7)
	track.add_theme_constant_override("v_separation", 7)
	parent.add_child(track)
	return track


static func show_stages(track: GridContainer, current: int, cost: int, primary: int, alternate: int = -1, character: int = -1, pair_price:int=-1) -> void:
	for old in track.get_children():
		track.remove_child(old)
		old.queue_free()
	var names := Catalog.STAGES
	for stage in range(names.size()):
		var is_current := current == stage
		var is_choice := stage == primary or stage == alternate
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size = Vector2(93, 96)
		var edge := Color("#68CFC0") if is_current else (Color("#E5AF62") if is_choice else Color.TRANSPARENT)
		var fill := Color("#17363A") if is_current else (Color("#383020") if is_choice else Color("#111D26"))
		tile.add_theme_stylebox_override("panel", UI.night_panel(fill, 10, edge, 5))
		track.add_child(tile)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 3)
		tile.add_child(column)
		var name_line := _stage_caption(names[stage], 17, UI.NIGHT_TEXT)
		column.add_child(name_line)
		var diagram := TextureRect.new()
		diagram.texture = Catalog.estate_card(character,stage)
		diagram.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		diagram.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		diagram.custom_minimum_size = Vector2(68, 76)
		diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not is_choice and not is_current:
			diagram.modulate.a = 0.70
		var tint := Color("#77D6C0") if is_current else Color("#F6C979")
		column.add_child(diagram)
		var state := "Hiện tại" if is_current else ("Đã qua" if current > stage else "Chưa mở")
		if is_choice:
			var charges: int = 1 if current < 0 or stage == primary else stage - current
			state = "$%d" % (pair_price if charges==2 and pair_price>=0 else cost*charges)
		column.add_child(_stage_caption(state, 14, tint if is_current or is_choice else Color("#B9C5CD")))


static func _stage_caption(value: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	return label
