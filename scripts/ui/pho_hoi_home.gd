extends "res://scripts/ui/foyer_layout.gd"

const Branding = preload("res://scripts/ui/branding.gd")
const Records = preload("res://scripts/core/offline_records.gd")
const Stage = preload("res://scripts/pho_hoi/lobby_stage.gd")
# Stroke paths use a 24px grid and render at double density.
const SYMBOLS := [
	"M3 8 Q4 5 7 5 H17 Q20 5 21 8 L23 17 Q22 21 19 19 L15 15 H9 L5 19 Q2 21 1 17 Z M5 10 H10 M7.5 7.5 V12.5 M15 11 h.3 M18 9 h.3",
	"M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 M2 12 H22 M12 2 Q4 12 12 22 Q20 12 12 2",
	"M4 3 H16 L21 8 V21 H3 V3 Z M7 3 V10 H16 V4 M7 21 V14 H17 V21",
	"M6 3 H18 V8 Q18 15 12 15 Q6 15 6 8 Z M6 5 H2 Q2 11 7 11 M18 5 H22 Q22 11 17 11 M12 15 V20 M7 21 H17",
	"M3 6 H8 M12 6 H21 M3 12 H14 M18 12 H21 M3 18 H6 M10 18 H21 M8 4 H12 V8 H8 Z M14 10 H18 V14 H14 Z M6 16 H10 V20 H6 Z",
	"M12 6 Q8 3 2 4 V19 Q8 18 12 21 Q16 18 22 19 V4 Q16 3 12 6 V21",
	"M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 M11 11 H12 V17 M11 17 H14 M12 7 V7.4",
	"M10 3 H3 V21 H10 M9 12 H22 M17 7 L22 12 L17 17"
]
var host_menu: Control
var stage := Stage.new()
var profile: Label
var actor_name: Label
var recent: Button
var recent_info: Label
var recent_title: Label
var latest := {}
var save_button: Button
var note: Label
var offline: Button
var shelf: Panel
var portraits: Array[Button] = []
const Profile = preload("res://scripts/ui/portal_profile.gd")
var profile_timer := 0.0

func reveal(item: Control) -> void:
	if not preload("res://scripts/ui/game_settings.gd").load_values().night_fx: return
	item.modulate.a = 0.0
	create_tween().tween_property(item,"modulate:a",1.0,0.24)

func _process(delta: float) -> void:
	profile_timer += delta
	if profile_timer < 0.75 or not is_visible_in_tree(): return
	profile_timer = 0.0
	_greeting()

func _greeting() -> void:
	var portal := Profile.display_name("")
	var who := portal if not portal.is_empty() else str(Records.load_records().profile_name)
	profile.text = "Chào mừng đến Phố Hội!" if who.is_empty() else "Xin chào, " + who
	if OS.has_feature("web"):
		note.text = "ZingMe  •  " + portal if not portal.is_empty() else "Bản Web   •   Khách"


func _ready() -> void:
	mount()
	host_menu = get_parent().get_parent()
	var left := panel(frame,12,14,432,632,Color("#0D1E2EEB"),Color("#796345"),28)
	var logo := TextureRect.new()
	logo.texture = Branding.LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	var halo := GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1,0.5)
	halo.gradient = Gradient.new()
	halo.gradient.colors = PackedColorArray([Color("#FCAE4944"),Color("#FDBF5F00")])
	var glow := TextureRect.new()
	glow.texture = halo
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	place(left,glow,0,0,432,216)
	var breath := create_tween().set_loops()
	breath.tween_property(glow,"modulate:a",0.48,2.4)
	breath.tween_property(glow,"modulate:a",1.0,2.4)
	place(left,logo,34,4,364,171)
	place(left,stage,39,169,354,306)
	actor_name = caption(left,"",74,476,284,43,25,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	action(left,"‹",33,475,46,44,_cycle.bind(-1),26)
	action(left,"›",353,475,46,44,_cycle.bind(1),26)
	caption(left,"Kéo để xoay   ·   Chạm để chào",20,520,392,30,16,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	for i in Cast.NAMES.size():
		var portrait := action(left,"",18+i*50,564,45,47,_pick.bind(i))
		portrait.icon = Cast.FACES[i]
		portrait.expand_icon = true
		portrait.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		portrait.tooltip_text = Cast.NAMES[i]
		portraits.append(portrait)
	shelf = panel(frame,464,14,684,632,Color("#10202FF7"),EDGE,28)
	caption(shelf,"PHỐ HỘI    /    v" + str(ProjectSettings.get_setting("application/config/version")),30,19,320,34,19,GOLD)
	profile = caption(shelf,"",30,51,620,47,31)
	if OS.has_feature("windows"):
		var updater:=preload("res://scripts/update/updater.gd").new()
		add_child(updater)
		var entry:=action(shelf,"Cập nhật",393,12,261,42,updater.open,17)
		updater.setup(host_menu,entry)
	else:
		caption(shelf,"BẢN WEB" if OS.has_feature("web") else "NSCT",430,19,224,34,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	recent = action(shelf,"",30,119,624,100,_quick)
	UI.night_action(recent)
	recent_title = caption(recent,"",24,10,566,43,25,UI.NIGHT_INK)
	recent_info = caption(recent,"",24,54,560,32,18,UI.NIGHT_INK)
	caption(recent,"›",564,20,54,56,38,UI.NIGHT_INK,HORIZONTAL_ALIGNMENT_CENTER)
	var opts := ["Chơi Offline","Chơi Online","Trận đã lưu","Thống kê & Xếp hạng","Cài đặt","Hướng dẫn chơi","Credits","Thoát game"]
	var callbacks := [host_menu.open_setup,host_menu.open_lobby,host_menu.open_saves,host_menu.open_records,host_menu.open_settings,host_menu.open_guide,host_menu.open_credits,_exit_game]
	for i in 8:
		if i == 7 and OS.has_feature("web"):
			continue
		var b := action(shelf,opts[i],30+(i%2)*319,234+floori(i/2.0)*75,305,63,callbacks[i],20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for key in ["normal","hover","pressed"]:
			b.get_theme_stylebox(key).content_margin_left = 22
		b.icon = _icon(i)
		b.add_theme_constant_override("icon_max_width",29)
		b.add_theme_constant_override("h_separation",14)
		b.add_theme_color_override("icon_normal_color",MINT if i < 4 else GOLD)
		b.add_theme_color_override("icon_hover_color",GOLD)
		if i == 0: offline = b
		if i == 2: save_button = b
	action(shelf,"Thành tích",30,542,183,58,host_menu.open_records.bind(true),18)
	var rematch := action(shelf,"Chơi lại",225,542,159,58,host_menu.rematch,18)
	rematch.tooltip_text = "Tạo trận mới với thiết lập Offline gần nhất"
	rematch.disabled = host_menu.last_setup().is_empty()
	note = caption(shelf,"",394,541,260,60,16,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	set_process(OS.has_feature("web"))
	reveal(frame)
	visibility_changed.connect(func(): stage.pause_preview(not is_visible_in_tree()))
	refresh()

func _icon(i: int) -> Texture2D:
	var img := Image.new()
	var svg := '<svg width="24" height="24" xmlns="http://www.w3.org/2000/svg"><path d="%s" stroke="#ffffff" fill="none" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>' % SYMBOLS[i]
	img.load_svg_from_string(svg,2.5)
	return ImageTexture.create_from_image(img)

func refresh() -> void:
	_greeting()
	latest = Slots.newest()
	if latest.is_empty():
		recent_title.text = "Bắt đầu trận đầu tiên"
		recent_info.text = "Chơi Offline cùng bạn bè hoặc đấu với máy"
	else:
		var state: Dictionary = latest.data.get("snapshot",latest.data)
		recent_title.text = "Tiếp tục trận gần nhất"
		recent_info.text = "%s   ·   Vòng %d   ·   %s" % ["Online" if latest.online else "Offline",state.round,latest.title]
	if not OS.has_feature("web"): note.text = "Việt Nam   •   NSCT"
	_show_actor()

func _show_actor() -> void:
	var index: int = host_menu.selections[0]
	for i in portraits.size():
		var chosen := index == i
		portraits[i].add_theme_stylebox_override("normal",UI.night_panel(Color("#36545A") if chosen else Color("#192F40"),12,GOLD if chosen else EDGE,2))
	actor_name.text = Cast.NAMES[index]
	stage.display(index,NetworkManager.TOKEN_COLORS[0])

func _pick(index: int) -> void:
	_cycle(index - host_menu.selections[0])

func _cycle(step: int) -> void:
	var seats: Array[int] = host_menu.selections
	var next := posmod(seats[0]+step,Cast.NAMES.size())
	var other := seats.find(next)
	if other > 0: seats[other] = seats[0]
	seats[0] = next
	host_menu._refresh_bot_settings()
	_show_actor()

func _quick() -> void:
	if latest.is_empty():
		host_menu.open_setup()
	else:
		host_menu.open_slot(latest.online,latest.id)

func _exit_game() -> void:
	get_tree().quit()
