extends Control
const Rules = preload("res://scripts/core/match_rules.gd")

const UI = preload("res://scripts/ui/ui_theme.gd")
const Records = preload("res://scripts/core/offline_records.gd")
const RecordsPanel = preload("res://scripts/ui/offline_records_panel.gd")
const OFFLINE_SAVE = preload("res://scripts/core/offline_checkpoint.gd")
const ReleaseInfo = preload("res://scripts/ui/release_info.gd")
const Branding = preload("res://scripts/ui/branding.gd")
const Settings = preload("res://scripts/ui/game_settings.gd")
const SettingsPanel = preload("res://scripts/ui/settings_panel.gd")

@export_file("*.tscn") var game_scene: String = ""
@export_file("*.tscn") var lobby_scene: String = ""
const OfflineLobby = preload("res://scripts/ui/offline_lobby.gd")
var setup: OfflineLobby
var count: Range
var mode: OptionButton
var minutes: SpinBox
var starting_money: SpinBox
var bot_count: Range
var bot_difficulty: OptionButton
var bot_note: Label
var status: Label
var info_panel: Control
var records_panel: Control
const Home = preload("res://scripts/ui/pho_hoi_home.gd")
const Browser = preload("res://scripts/ui/save_browser.gd")
const Slots = preload("res://scripts/core/save_slots.gd")
var menu_scroll: Control
var home: Home
var browser: Browser
var selections: Array[int] = []
const CastCatalog = preload("res://scripts/pho_hoi/catalog.gd")
var character_button: Button
var picker: CanvasLayer

func _ready() -> void:
	AudioManager.play_music("menu")
	theme = UI.night()
	Settings.apply(Settings.load_values())
	Branding.add_background(self)
	var sky := preload("res://scripts/ui/lantern_sky.gd").new()
	add_child(sky)
	sky.set_process(Settings.load_values().night_fx)
	visibility_changed.connect(func(): sky.set_process(is_visible_in_tree() and Settings.load_values().night_fx))
	menu_scroll = Control.new()
	add_child(menu_scroll)
	menu_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	setup = OfflineLobby.new()
	setup.hide()
	menu_scroll.add_child(setup)
	count = setup.count
	bot_count = setup.bots
	bot_note = setup.bot_note
	bot_difficulty = setup.difficulty
	minutes = setup.minutes
	mode = setup.mode
	starting_money = setup.funds
	character_button = setup.group_button
	status = setup.summary
	count.value_changed.connect(func(total: float):
		bot_count.max_value = int(total) - 1
		_refresh_bot_settings())
	bot_count.value_changed.connect(func(_value: float): _refresh_bot_settings())
	_refresh_bot_settings()
	home = Home.new()
	menu_scroll.add_child(home)
	home.visibility_changed.connect(func(): sky.set_process(home.is_visible_in_tree() and Settings.load_values().night_fx))
	preload("res://scripts/ui/portal_profile.gd").ready()
	if get_tree().has_meta("offline_restore_error"):
		home.note.text = str(get_tree().get_meta("offline_restore_error"))
		get_tree().remove_meta("offline_restore_error")

func open_setup() -> void:
	home.hide()
	setup.viewed = 0
	setup.show()
	home.reveal(setup.frame)

func close_setup() -> void:
	setup.hide()
	setup.release_stage()
	home.refresh()
	home.show()
	home.offline.grab_focus()

func open_saves() -> void:
	if is_instance_valid(browser): return
	browser = Browser.new()
	var from_setup := setup.visible
	browser.online = false if from_setup else home.latest.get("online",false)
	menu_scroll.hide()
	browser.closed.connect(func():
		browser = null
		home.refresh()
		menu_scroll.show()
		if from_setup: setup.saves.grab_focus()
		else: home.save_button.grab_focus())
	browser.chosen.connect(open_slot)
	add_child(browser)

func open_slot(online: bool, id: String) -> void:
	var row := Slots.fetch(online,id)
	if row.is_empty():
		if is_instance_valid(browser): browser.close()
		home.refresh()
		var note := setup.summary if setup.visible else home.note
		note.text = "Không đọc được bản lưu. Hãy chọn một trận khác."
		return
	if online:
		if not is_instance_valid(browser):
			open_saves()
			browser._reload(true,id)
			browser._resume()
			return
		get_tree().set_meta("open_online_slot",id)
		open_lobby()
	else:
		resume_offline(row.data)

func _refresh_bot_settings() -> void:
	var machines := int(bot_count.value)
	var people := int(count.value) - machines
	selections = CastCatalog.assign_seats(selections.slice(0, people), int(count.value))
	bot_difficulty.disabled = machines == 0
	bot_note.text = "%d người • %d máy" % [people, machines]
	setup.refresh()

func add_label(parent: VBoxContainer, value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func add_button(parent: VBoxContainer, value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 46
	parent.add_child(button)
	button.pressed.connect(action)
	return button

func _choose_character() -> void:
	if is_instance_valid(picker):
		return
	picker = preload("res://scripts/pho_hoi/picker.gd").new()
	setup.pause_for_picker(true)
	picker.tree_exited.connect(_resume_setup)
	picker.confirmed.connect(func(value: Array[int]):
		selections = value
		_refresh_bot_settings())
	var humans := int(count.value - bot_count.value)
	picker.open_offline(self, selections, int(count.value), humans)
	if setup.visible and setup.viewed > 0 and setup.viewed < humans:
		picker._seat(setup.viewed)

func _resume_setup() -> void:
	if is_inside_tree() and is_instance_valid(setup) and not is_queued_for_deletion():
		setup.pause_for_picker(false)

const LAST := "user://last_offline_v5.cfg"

func last_setup() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(LAST) != OK: return {}
	var value: Variant = cfg.get_value("game","setup",{})
	if not value is Dictionary: return {}
	for key in ["count","bot_count","bot_difficulty","mode","minutes","starting_money"]:
		if not value.get(key) is int: return {}
	if value.count < 2 or value.count > 6 or value.bot_count < 0 or value.bot_count >= value.count: return {}
	if value.bot_difficulty not in [0,1,2] or value.minutes < 1 or value.minutes > 180: return {}
	if value.starting_money < starting_money.min_value or value.starting_money > starting_money.max_value: return {}
	if not Rules.valid(value.get("rules")) or not Rules.error(value.mode,value.starting_money,value.count,value.rules).is_empty(): return {}
	for key in ["characters","bot_styles","classic_seats"]:
		if not value.get(key) is Array or value[key].size() != (value.bot_count if key=="bot_styles" else value.count): return {}
	for i in value.characters:
		if not i is int or i < 0 or i >= CastCatalog.NAMES.size(): return {}
	for b in value.classic_seats:
		if not b is bool: return {}
	for i in value.bot_styles:
		if not i is int or i < -1 or i > 5: return {}
	return value

func rematch() -> void:
	var prior := last_setup()
	if prior.is_empty():
		open_setup()
		return
	count.value = prior.count
	bot_count.value = prior.bot_count
	bot_difficulty.select(prior.bot_difficulty)
	selections.assign(prior.characters)
	for i in prior.count: setup.classic_seats[i] = prior.classic_seats[i]
	for i in prior.bot_count: setup.personas[i] = prior.bot_styles[i]
	setup._accept_rules(prior.mode,prior.minutes,prior.starting_money,prior.rules)
	_refresh_bot_settings()
	open_game()

func open_game() -> void:
	if not Rules.error(mode.selected,int(starting_money.value),int(count.value),setup.rules).is_empty(): return
	if not valid_scene(game_scene):
		return
	if NetworkManager.is_connected or NetworkManager.is_connecting:
		NetworkManager.disconnect_game()
	var local_name := preload("res://scripts/ui/portal_profile.gd").display_name(Records.load_records()["profile_name"])
	get_tree().set_meta("offline_setup", {"rules":setup.rules.duplicate(),"classic_seats": setup.classic_seats.slice(0,int(count.value)), "characters": selections.duplicate(), "profile_name": local_name, "profile_id": Records.PROFILE_ID, "count": int(count.value), "mode": mode.selected, "minutes": int(minutes.value), "starting_money": int(starting_money.value), "bot_count": int(bot_count.value), "bot_difficulty": bot_difficulty.selected, "bot_styles":setup.personas.slice(0,int(bot_count.value))})
	var options: Dictionary = get_tree().get_meta("offline_setup").duplicate(true)
	options.erase("profile_name")
	options.erase("profile_id")
	var cfg := ConfigFile.new()
	cfg.set_value("game","setup",options)
	var error := get_tree().change_scene_to_file(game_scene)
	if error == OK:
		if cfg.save(LAST) != OK: push_warning("Không thể lưu thiết lập chơi lại.")
	else:
		get_tree().remove_meta("offline_setup")
		status.text = "Không tải được game: %s" % error

func resume_offline(saved: Dictionary = {}) -> void:
	if not valid_scene(game_scene):
		return
	if saved.is_empty(): saved = OFFLINE_SAVE.load_match()
	if saved.is_empty():
		status.text = "Không đọc được bản lưu Offline. Bạn vẫn có thể bắt đầu trận mới."
		return
	if NetworkManager.is_connected or NetworkManager.is_connecting:
		NetworkManager.disconnect_game()
	get_tree().set_meta("offline_setup", saved["setup"])
	get_tree().set_meta("offline_restore", saved)
	var error := get_tree().change_scene_to_file(game_scene)
	if error != OK:
		get_tree().remove_meta("offline_setup")
		get_tree().remove_meta("offline_restore")
		status.text = "Không mở được bản lưu (%d)." % error


func open_lobby() -> void:
	if not valid_scene(lobby_scene) or not valid_scene(game_scene):
		return
	if get_tree().has_meta("offline_setup"):
		get_tree().remove_meta("offline_setup")
	NetworkManager.main_scene_path = game_scene
	var error := get_tree().change_scene_to_file(lobby_scene)
	if error != OK:
		get_tree().remove_meta("open_online_slot")
		if is_instance_valid(browser): browser.close()
		home.note.text = "Không tải được phòng chờ (%d)." % error

func valid_scene(path: String) -> bool:
	if path.is_empty() or path == scene_file_path or not ResourceLoader.exists(path, "PackedScene"):
		status.text = "Hãy cấu hình Game Scene và Lobby Scene trong Inspector."
		return false
	return true

func open_records(medals := false) -> void:
	if is_instance_valid(records_panel):
		return
	records_panel = RecordsPanel.new()
	menu_scroll.hide()
	add_child(records_panel)
	records_panel.closed.connect(close_records)
	if medals: records_panel._page(3)

func close_records() -> void:
	if is_instance_valid(records_panel):
		records_panel.hide()
		records_panel.queue_free()
		records_panel = null
		home.refresh()
		menu_scroll.show()

func open_settings() -> void:
	var panel := SettingsPanel.new()
	home.hide()
	panel.tree_exited.connect(func():
		if is_inside_tree(): home.show())
	add_child(panel)

func open_guide() -> void:
	open_info("HƯỚNG DẪN CHƠI")

func open_credits() -> void:
	open_info("CREDITS")

func open_info(heading: String) -> void:
	if is_instance_valid(info_panel):
		return
	home.hide()
	info_panel = PanelContainer.new()
	add_child(info_panel)
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info_panel.add_theme_stylebox_override("panel", UI.night_panel(UI.NIGHT_SURFACE, 18, Color.TRANSPARENT, 18))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	info_panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "CẨM NANG TỶ PHÚ" if heading != "CREDITS" else "CREDITS  /  v" + str(ProjectSettings.get_setting("application/config/version"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	header.add_child(title)
	var exit := Button.new()
	exit.text = "X  THOÁT"
	exit.pressed.connect(close_info)
	header.add_child(exit)
	var layout := HBoxContainer.new()
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 16)
	column.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	if heading == "CREDITS":
		layout.add_child(scroll)
		scroll.add_child(body)
		Branding.add_logo(body, 110)
		_info_card(body, "NSCT", "GAME DESIGN & DEVELOPMENT", "Thiết kế và phát triển Cờ Tỷ Phú Việt Nam")
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		body.add_child(grid)
		for item in ReleaseInfo.CREDIT_CARDS:
			_info_card(grid, item[0], item[1], item[2])
		_info_card(body, "CẢM ƠN BẠN ĐÃ CHƠI!", "", "Nguồn âm thanh chi tiết cần được xác minh trước khi phân phối công khai. Xem thông báo giấy phép đi kèm game.")
	else:
		var nav_scroll := ScrollContainer.new()
		nav_scroll.custom_minimum_size.x = 220
		nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		layout.add_child(nav_scroll)
		var nav := VBoxContainer.new()
		nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav_scroll.add_child(nav)
		layout.add_child(scroll)
		scroll.add_child(body)
		var group := ButtonGroup.new()
		for i in range(ReleaseInfo.SECTIONS.size()):
			var button := Button.new()
			button.text = "%02d  %s" % [i + 1, ReleaseInfo.SECTIONS[i][0]]
			button.custom_minimum_size.y = 38
			button.toggle_mode = true
			button.button_group = group
			nav.add_child(button)
			button.pressed.connect(_show_guide_section.bind(i, body, scroll))
			if i == 0: button.button_pressed = true
		_show_guide_section(0, body, scroll)
	add_button(column, "←  QUAY VỀ MENU CHÍNH", close_info)
	exit.grab_focus()

func _info_card(parent: Container, heading: String, subtitle: String, detail: String) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := Branding.panel_style()
	style.bg_color = Color("#203C30")
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = heading
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#E5C77F"))
	box.add_child(title)
	if not subtitle.is_empty(): add_label(box, subtitle)
	add_label(box, detail)

func _show_guide_section(index: int, body: VBoxContainer, scroll: ScrollContainer) -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var section: Array = ReleaseInfo.SECTIONS[index]
	_info_card(body, section[0], section[1], section[2])
	for item in section[3]:
		_info_card(body, item[0], "", item[1])
	scroll.set_deferred("scroll_vertical", 0)

func close_info() -> void:
	if is_instance_valid(info_panel):
		info_panel.queue_free()
		info_panel = null
		home.show()

func _unhandled_input(event: InputEvent) -> void:
	if setup.is_visible_in_tree() and not is_instance_valid(picker) and not is_instance_valid(browser) and event.is_action_pressed("ui_cancel"):
		close_setup()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(records_panel) and event.is_action_pressed("ui_cancel"):
		close_records()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(info_panel) and event.is_action_pressed("ui_cancel"):
		close_info()
		get_viewport().set_input_as_handled()
