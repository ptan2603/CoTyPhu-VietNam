extends "res://scripts/ui/foyer_layout.gd"
# Editor-only sandbox. No writes to saves, no network, no active turns.
const City=preload("res://scripts/core/city_events.gd")
const Rules=preload("res://scripts/core/match_rules.gd")
const Atlas=preload("res://scripts/board/destinations.gd")
var game:Node
var page:=0
var index:=0
var buttons:Array[Button]=[]
var entries:Array=[]
var heading:Label
var detail:Label
var overlay:=CanvasLayer.new()
var deck:Panel
var demo:Panel
var notes:Label
var panel_card:=CardPanel.new()
var original:Dictionary

func _ready()->void:
	var scene=preload("res://scenes/main/main.tscn").instantiate()
	game=scene
	game.visual_preview=true
	game.get_node("PlayerManager").player_count=2
	add_child(game)
	AudioManager.stop_music()
	game.set_process(false)
	game.set_process_input(false)
	game.turn_manager.set_process(false)
	game.turn_manager.round_number=3
	game.get_node("UI").hide()
	game.player_hud.set_process(false)
	game.player_hud.hide()
	game.gameplay_feedback.feed.dismiss()
	for i in 2:
		var p=game.player_manager.players[i]
		p.tile_position=[6,26][i]
		for id in [[1,3,9,13,18,21],[11,16,19,23,29,34,39]][i]:
			game.property_manager.property_owners[id]=i
			p.add_property(id)
			game.building_manager.building_levels[id]=1+id%4
			game.building_manager.update_building_model(id,false)
	game.player_manager.refresh_token_positions()
	original=City.capture()
	mount()
	remove_child(frame)
	overlay.layer=90
	add_child(overlay)
	overlay.add_child(frame)
	frame.theme=UI.night()
	var bar:=panel(frame,0,0,1160,58,Color("#0e202ffb"))
	caption(bar,"PHỐ HỘI   /   4.5",20,0,225,58,22,GOLD)
	for i in 3:
		buttons.append(action(bar,["1   Hội chợ","2   Sự kiện","3   Thẻ mới"][i],256+180*i,7,168,44,choose.bind(i),19))
	caption(bar,"←   →    Xem tiếp       F8    Thoát",795,0,342,58,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	demo=panel(frame,337,213,486,96,Color("#0c2233f9"),GOLD)
	heading=caption(demo,"",8,6,470,41,23,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	detail=caption(demo,"",8,49,470,32,18,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	var bar2:=panel(frame,0,602,1160,58,Color("#0e202ffb"))
	action(bar2,"‹",10,7,66,44,step.bind(-1),26)
	action(bar2,"›",1084,7,66,44,step.bind(1),26)
	notes=caption(bar2,"",80,0,1000,58,18,UI.NIGHT_TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	deck=panel(frame,0,67,1160,526,Color("#0e202ff7"))
	var sample:=Control.new()
	place(deck,sample,0,0,488,526)
	sample.add_child(panel_card)
	panel_card.card_confirmed.connect(_reshow)
	caption(deck,"CƠ HỘI     /     12 THẺ",510,7,605,35,17,Color("#ffb5a4"))
	caption(deck,"KHÍ VẬN     /     11 THẺ",510,256,605,35,17,MINT)
	for group in 2:
		for c in (game.card_manager.chance_cards if group==0 else game.card_manager.fortune_cards):
			if c.id<27: continue
			var j:=entries.size()-12*group
			var b:=action(deck,c.title,510+(j%2)*315,44+group*249+floori(j/2.0)*34,306,31,pick.bind(entries.size()),16)
			entries.append([c,b])
	choose(0)

func choose(which:int)->void:
	page=which
	for i in 3:
		buttons[i].modulate=Color.WHITE if i==page else Color("#97adb8")
	deck.visible=page==2
	demo.visible=page!=2
	pick(0)

func step(amount:int)->void:
	pick(posmod(index+amount,[3,17,23][page]))

func _reshow()->void:
	notes.text="Đang xem thử · Lựa chọn không thay đổi tiền hoặc bản lưu"
	panel_card.show_card("chance" if index<12 else "fortune",entries[index][0])

func pick(i:int)->void:
	index=i
	var fx=game.property_effects
	if page==2:
		_reshow()
		for slot in entries.size():
			entries[slot][1].modulate=Color.WHITE if slot==i else Color("#98b9c4")
		notes.text="Thẻ %02d / 23     •     Chọn tên thẻ để xem nội dung     •     Bàn thử không ghi vào bản lưu"%(i+1)
		return
	City.restore(original,3)
	fx.festival_tile=-1
	fx.shields.clear()
	for p in game.player_manager.players: p.money=1500
	if page==0:
		City.fairs=[1,13,29]
		if i>0: fx.festival_tile=1 if i==1 else 3
		heading.text=["Hội chợ đèn lồng","Hội chợ và Lễ hội","Chuyển Lễ hội sang ô khác"][i]
		detail.text="Tân Kỳ Tân Quý   •   ×%s   •   $%d tiền thuê"%[("7,5" if i==1 else "2,5"),game.property_manager.get_rent(1)]
		notes.text=["3 ô mẫu có đèn lồng    •    Bấm → để tổ chức Lễ hội trên ô Hội chợ","×2,5 nhân ×3 = ×7,5    •    Bấm → để chuyển Lễ hội","Cả 3 Hội chợ vẫn còn    •    Bấm → để xem lại"][i]
	else:
		City.kind=i
		City.last=i
		if i!=City.FAIR: City.fairs=[]
		City.activate(game)
		heading.text=City.EVENTS[i][0]
		detail.text=City.EVENTS[i][1]
		notes.text="%02d / 17    •    %s    •    Minh họa trên bàn Phố Hội"%[i+1,"Toàn bàn" if i<12 else Atlas.NAMES[i-12]]
	fx.sync_visuals()
	game.gameplay_feedback.feed.dismiss()

func _input(e:InputEvent)->void:
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.keycode:
		KEY_LEFT: step(-1)
		KEY_RIGHT: step(1)
		KEY_1,KEY_2,KEY_3: choose(e.keycode-KEY_1)
		_: return
	get_viewport().set_input_as_handled()
