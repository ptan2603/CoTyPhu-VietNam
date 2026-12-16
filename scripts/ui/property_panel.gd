class_name PropertyPanel
extends Control

const UI = preload("res://scripts/ui/ui_theme.gd")
const Visuals = preload("res://scripts/board/board_visuals.gd")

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
var stake_frame: SubViewportContainer
var stake_view: SubViewport
var stake_scene: Node3D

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
	content.add_child(_stage_caption("MUA TÀI SẢN", 15, Color("#D8B477")))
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
	_make_stake_preview(info)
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
	stake_frame.visible = kind == "property"
	if stake_frame.visible:
		for old in stake_scene.get_children():
			stake_scene.remove_child(old)
			old.queue_free()
		Visuals.land_stake(stake_scene, player.player_color)
	var price: int = properties.get_price(current_tile)
	var rent: int = properties.get_rent_at_level(current_tile, 0)
	if kind in ["station", "utility"]:
		rent = properties.get_transport_utility_rent(current_tile, player.player_id, true)
	details.text = "Giá mua: $%d\nTiền thuê: $%d\nTiền mặt: $%d" % [price, rent, player.money]
	if kind == "property":
		details.text += "\nChỉ mua đất. Xây nhà khi quay lại và dừng trên ô của bạn."
	buy_button.text = ("Mua đất" if kind == "property" else "Mua tài sản") + " • $%d" % price
	buy_button.disabled = not properties.can_buy(player.player_id, current_tile, 0)
	track.visible = kind == "property"
	if track.visible:
		show_stages(track, -1, price, 0 if not buy_button.disabled else -1)
	summary.text = "Sau khi mua: $%d" % (player.money - price) if not buy_button.disabled else "Chưa đủ điều kiện mua."
	decision_pending = true
	show()
	if stake_frame.visible:
		stake_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _buy() -> void:
	if not buy_button.disabled:
		_finish(0)


func _finish(level: int) -> void:
	if not decision_pending:
		return
	decision_pending = false
	hide()
	decision_made.emit(level)


func _make_stake_preview(parent: Control) -> void:
	stake_frame = SubViewportContainer.new()
	stake_frame.name = "LandStakePreview"
	stake_frame.custom_minimum_size = Vector2(86, 86)
	stake_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stake_frame.stretch = true
	stake_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stake_frame)
	stake_view = SubViewport.new()
	stake_view.size = Vector2i(86, 86)
	stake_view.own_world_3d = true
	stake_view.transparent_bg = true
	stake_view.gui_disable_input = true
	stake_frame.add_child(stake_view)
	stake_scene = Node3D.new()
	stake_view.add_child(stake_scene)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.85
	stake_view.add_child(camera)
	camera.position = Vector3(1.1, 1.03, 2.10)
	camera.look_at(Vector3(0.0, 0.27, 0.0))
	camera.make_current()

# Shared construction track: a glance at the current and reachable stages,
# without turning the preview cards into extra purchase controls.
static func construction_track(parent: BoxContainer) -> GridContainer:
	var track := GridContainer.new()
	track.columns = 5
	track.add_theme_constant_override("h_separation", 7)
	track.add_theme_constant_override("v_separation", 7)
	parent.add_child(track)
	return track


static func show_stages(track: GridContainer, current: int, cost: int, primary: int, alternate: int = -1) -> void:
	for old in track.get_children():
		track.remove_child(old)
		old.queue_free()
	var names := ["Đất nền", "1 nhà", "2 nhà", "3 nhà", "Khách sạn"]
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
		var diagram := Control.new()
		diagram.custom_minimum_size = Vector2(52, 38)
		diagram.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tint := Color("#77D6C0") if is_current else (Color("#F6C979") if is_choice else Color("#84949C"))
		diagram.draw.connect(_draw_stage.bind(diagram, stage, tint))
		column.add_child(diagram)
		var state := "Hiện tại" if is_current else ("Đã qua" if current > stage else "Chưa mở")
		if is_choice:
			var charges: int = 1 if current < 0 or stage == primary else stage - current
			state = "$%d" % (cost * charges)
		column.add_child(_stage_caption(state, 14, tint if is_current or is_choice else Color("#B9C5CD")))


static func _stage_caption(value: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	return label


static func _draw_stage(canvas: Control, level: int, tint: Color) -> void:
	var mid := canvas.size.x * 0.5
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(mid - 24, 28), Vector2(mid, 22), Vector2(mid + 24, 28), Vector2(mid, 36)]), tint.darkened(0.45))
	if level == 0:
		canvas.draw_line(Vector2(mid, 27), Vector2(mid, 6), tint.lightened(0.25), 2.5, true)
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(mid, 6), Vector2(mid + 17, 10), Vector2(mid, 15)]), tint)
		return
	if level == 4:
		canvas.draw_rect(Rect2(mid - 12, 7, 24, 21), tint.darkened(0.12))
		canvas.draw_rect(Rect2(mid - 14, 4, 28, 4), tint.lightened(0.23))
		for x in [-8, -2, 4]:
			for y in [11, 17]:
				canvas.draw_rect(Rect2(mid + x, y, 3, 4), tint.darkened(0.65))
		return
	for j in range(level):
		var x := mid + (float(j) - (level - 1) / 2.0) * 14.0
		canvas.draw_rect(Rect2(x - 5, 19, 10, 9), tint.darkened(0.14))
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 7, 20), Vector2(x, 12), Vector2(x + 7, 20)]), tint.lightened(0.12))
		canvas.draw_rect(Rect2(x - 1, 23, 3, 5), tint.darkened(0.65))
