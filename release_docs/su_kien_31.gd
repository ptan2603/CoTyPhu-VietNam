extends Node
# F6 only. The gallery and both sample scenes are excluded by the Windows preset.
const City=preload("res://scripts/core/city_events.gd")
const UI=preload("res://scripts/ui/ui_theme.gd")
const Gallery=preload("res://release_docs/thu_vien_the_31.gd")
@export var start_with_cards:=false
var game:Node
var gallery:=Gallery.new()
var overlay:=CanvasLayer.new()
var dock:=Control.new()
var label:=Label.new()
var open_cards:=Button.new()
var advance:=Button.new()
var testing:=false
var current_event:=0
var generation:=0

func _ready() -> void:
	_new_board()
	overlay.layer=80
	add_child(overlay)
	overlay.add_child(dock)
	dock.theme=UI.night()
	dock.size=Vector2(900,74)
	dock.mouse_filter=Control.MOUSE_FILTER_IGNORE
	dock.add_child(label)
	label.position=Vector2(0,0)
	label.size=Vector2(514,74)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",17)
	label.add_theme_color_override("font_color",UI.GOLD)
	label.add_theme_stylebox_override("normal",UI.night_panel(Color("#0e1e2dfc"),16,UI.NIGHT_LINE,3))
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter=Control.MOUSE_FILTER_PASS
	for button in [advance,open_cards]:
		dock.add_child(button)
		button.size=Vector2(180,56)
		button.position=Vector2(526 if button==advance else 720,9)
		button.add_theme_font_size_override("font_size",18)
		button.focus_mode=Control.FOCUS_NONE
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	UI.night_action(open_cards)
	open_cards.pressed.connect(show_cards)
	advance.pressed.connect(_advance)
	get_viewport().size_changed.connect(_layout)
	_layout()
	overlay.add_child(gallery)
	gallery.setup(game.card_manager)
	gallery.play_requested.connect(try_card)
	gallery.events_requested.connect(_events)
	if start_with_cards: show_cards()
	else: _events()

func _layout() -> void:
	var view:=get_viewport().get_visible_rect().size
	var k:=minf(view.y/990.0,view.x/1520.0)
	dock.scale=Vector2.ONE*k
	dock.position=Vector2((view.x-dock.size.x*k)/2,view.y-81*k).round()

func _new_board() -> void:
	generation+=1
	if is_instance_valid(game):
		remove_child(game)
		game.queue_free()
	game=preload("res://scenes/main/main.tscn").instantiate()
	game.visual_preview=true
	game.get_node("PlayerManager").player_count=2
	add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.turn_manager.set_process(false)
	var hud=game.player_hud
	hud.set_process(false)
	for c in [hud.roll,hud.end,hud.waiting,hud.chat,hud.history,hud.fps_label,hud.menu]:
		c.hide()
	game.roll_button.disabled=true
	game.turn_manager.round_number=3
	hud.round_label.text="Bàn mẫu    •    Vòng 3"
	for i in 2:
		var p:PlayerData=game.player_manager.players[i]
		var id:int=[1,11][i]
		p.tile_position=id
		p.add_property(id)
		game.property_manager.property_owners[id]=i
		game.building_manager.building_levels[id]=1
		game.building_manager.update_building_model(id,false)
		game.property_effects._refresh(id)
	game.player_manager.refresh_token_positions()
	game.player_manager.players_updated.emit()
	game.property_effects.sync_visuals()

func _events() -> void:
	gallery.hide()
	dock.show()
	label.tooltip_text="Tiền thuê và giá xây ở ô 1, giá mua đất ở ô 3."
	advance.text="Đổi sự kiện"
	open_cards.text="Xem thẻ  [T]"
	show_event(current_event)

func show_cards() -> void:
	if testing:
		testing=false
		_new_board()
	dock.hide()
	gallery.show()
	gallery.select(gallery.index)

func _advance() -> void:
	if testing:
		show_cards()
		gallery.shift(1)
	else:
		show_event((current_event+1)%6)

func show_event(id:int) -> void:
	current_event=id
	City.restore({"format":45,"kind":id,"last":id},3)
	game.property_effects.sync_visuals()
	label.text="Xuất phát $%d  •  Thuê $%d  •  Xây $%d  •  Mua $%d\n1–6  Đổi sự kiện     0  Giá thường     F8  Dừng"%[City.salary(200,0),game.property_manager.get_rent(1),game.building_manager.get_build_cost(1),game.property_manager.get_price(3)]

func try_card(n:int) -> void:
	testing=true
	gallery.hide()
	dock.show()
	label.tooltip_text=""
	advance.text="Thẻ kế tiếp"
	open_cards.text="Danh sách  [Esc]"
	var run_id:=generation
	var card:Dictionary=gallery.cards[n]
	var effect:String=card.action
	var event:=City.TET if effect=="double_go" else -1
	City.restore({"kind":event,"last":event},3)
	game.property_effects.sync_visuals()
	var p:PlayerData=game.player_manager.players[0]
	var before:=p.money
	var bm:BuildingManager=game.building_manager
	var rent:int=game.property_manager.get_rent(11)
	var normal_cost:=bm.get_build_cost(1)
	game.turn_manager.set_state(TurnManager.TurnState.RESOLVING_TILE)
	var deck:="chance" if n<4 else "fortune"
	var pool:Array=game.card_manager.chance_deck if n<4 else game.card_manager.fortune_deck
	pool.append(card.duplicate(true))
	label.text="%s\nChọn ô đang sáng để thử thẻ."%card.title
	# Play the exact card shown in the gallery, through the normal offline handler.
	game.card_panel._on_confirm_pressed.call_deferred()
	await game.resolve_card_tile(p,deck)
	if run_id!=generation or not testing: return
	var result:String=game.turn_manager.status_message
	match effect:
		"teleport":
			result="Đã đến ô %d   ·   Số dư $%d"%[p.tile_position,p.money]
		"swap":
			result="Người 1 đến ô %d   ·   Người 2 đến ô %d"%[p.tile_position,game.player_manager.players[1].tile_position]
		"freeze":
			result="Thuê ô 11   $%d → $%d   ·   Còn %d vòng"%[rent,game.property_manager.get_rent(11),game.property_effects.remaining(11)]
		"dividend":
			result="Một tài sản   ·   Số dư $%d → $%d"%[before,p.money]
		"rent_pass":
			p.set_tile_position(11)
			game.player_manager.refresh_token_positions()
			await game.resolve_property(p)
			if run_id!=generation or not testing: return
			result="Tiền thuê $%d   ·   Đã trả $%d   ·   Số dư $%d"%[rent,before-p.money,p.money]
		"double_go":
			p.set_tile_position(0)
			game.player_manager.refresh_token_positions()
			game._collect_start_reward(0)
			result="Thưởng Tết ×2 và thẻ ×2   ·   Nhận $%d"%(p.money-before)
		"build_coupon":
			if bm.build(0,1):
				result="Xây nhà thứ hai   ·   Giá $%d → $%d"%[normal_cost,before-p.money]
		"insurance":
			game.property_effects.apply_card(1,"earthquake",1)
			result="Sau động đất   ·   Ô 1 còn %d nhà"%bm.get_level(1)
	game.property_effects.sync_visuals()
	label.text="%s\n%s"%[card.title,result]

func _input(e:InputEvent) -> void:
	if not e is InputEventKey or not e.pressed or e.echo: return
	var key:int=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
	if gallery.visible:
		if key>=KEY_1 and key<=KEY_8: gallery.select(key-KEY_1)
		elif key==KEY_LEFT: gallery.shift(-1)
		elif key in [KEY_RIGHT,KEY_SPACE]: gallery.shift(1)
		elif key in [KEY_ESCAPE,KEY_T]: _events()
		else: return
	elif key==KEY_T or (testing and key==KEY_ESCAPE): show_cards()
	elif not testing and key>=KEY_0 and key<=KEY_6: show_event(key-KEY_1)
	elif not testing and key==KEY_SPACE: _advance()
	else: return
	get_viewport().set_input_as_handled()
