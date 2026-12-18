extends Node
# Editor-only comparison. All six columns of input use the same board.
const Layout=preload("res://scripts/ui/foyer_layout.gd")
const Styles=preload("res://scripts/core/bot_styles.gd")
const Bot=preload("res://scripts/core/offline_bot.gd")
const UI=preload("res://scripts/ui/ui_theme.gd")
const TESTS:=[
	["Mua đất",220,"Máy dừng ở Quang Trung ($100). Mua ngay hay giữ tiền cho lượt sau?"],
	["Gom màu",160,"Máy có ô Bàn Cờ. Mua Tân Kỳ Tân Quý ($60) sẽ hoàn thành nhóm xanh lá."],
	["Xây nhà",205,"Máy có đất trống ở ô 1. Mỗi nhà giá $50. Có thể xây một hoặc hai nhà."],
	["Bến xe",325,"Máy có thể mua bến xe An Sương với $200. Đây là bến xe đầu tiên."],
	["Chặn bộ",155,"Đối thủ đã có ô 3. Mua ô 1 với $60 sẽ chặn họ hoàn thành nhóm màu."],
	["Dịch chuyển",900,"Chọn giữa ô cuối của bộ màu, đất có thể xây nhà, bến xe và ô đối thủ đang cần."]
]
var game:Node
var bot:Bot
var layout:=Layout.new()
var info:Label
var level:Button
var wallet:Label
var tabs:Array[Button]=[]
var decisions:Array[Label]=[]
var why:Array[Label]=[]
var money:=0
var selected:=0

func _ready() -> void:
	game=preload("res://scenes/main/main.tscn").instantiate()
	game.visual_preview=true
	game.get_node("PlayerManager").player_count=3
	add_child(game)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.get_node("UI").hide()
	game.gameplay_feedback.hide()
	var pm=game.player_manager
	pm.offline_bot_seats.assign([1])
	pm.offline_bot_styles.assign([0])
	pm.set_active_player(1)
	game.turn_manager.set_state(TurnManager.TurnState.RESOLVING_TILE)
	bot=Bot.new(game,pm.offline_bot_seats,2)
	bot.explain=false
	var layer:=CanvasLayer.new()
	layer.layer=90
	add_child(layer)
	var shade:=ColorRect.new()
	shade.color=Color("#07121de6")
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(layout)
	layout.mount()
	var frame:=layout.frame
	var top:=layout.panel(frame,0,0,1160,72)
	layout.caption(top,"PHỐ HỘI",20,0,140,72,23,UI.GOLD)
	layout.caption(top,"So sánh quyết định AI",163,0,493,72,28)
	layout.caption(top,"Cùng bàn  •  Cùng vốn",620,0,303,72,18,UI.NIGHT_MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	level=layout.action(top,"",948,11,192,50,_cycle,18,"primary")
	for i in 6:
		tabs.append(layout.action(frame,"%d   %s"%[i+1,TESTS[i][0]],195*i,86,185,50,choose.bind(i),17))
	var scene:=layout.panel(frame,0,150,1160,76,Color("#173543"))
	info=layout.caption(scene,"",18,6,832,64,18)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	layout.action(scene,"−",866,13,56,50,_adjust.bind(-50))
	wallet=layout.caption(scene,"",922,0,162,76,23,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	layout.action(scene,"+",1084,13,56,50,_adjust.bind(50))
	for i in 6:
		var row:=layout.panel(frame,0,240+60*i,1160,54,Color("#172c3b") if i%2==0 else Color("#102230"))
		layout.place(row,Layout.Cast.portrait(i,44),12,5,44,44)
		layout.caption(row,Styles.NAMES[i],71,0,210,54,19,UI.GOLD)
		decisions.append(layout.caption(row,"",282,0,254,54,19,UI.NIGHT_MINT))
		why.append(layout.caption(row,"",554,0,590,54,17))
	layout.caption(frame,"1–6  Chọn tình huống      •      + / −  Đổi vốn      •      D  Đổi độ khó      •      F8  Dừng",4,608,1130,46,18,UI.NIGHT_MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	choose(0)

func _cycle() -> void:
	bot.difficulty=(bot.difficulty+1)%3
	_refresh()

func _adjust(delta:int) -> void:
	money=clampi(money+delta,0,5000)
	_refresh()

func choose(n:int) -> void:
	selected=n
	money=TESTS[n][1]
	info.text=TESTS[n][2]
	for i in tabs.size():
		tabs[i].add_theme_stylebox_override("normal",UI.night_panel(Color("#19504D") if i==n else Color("#1b3041"),13,UI.NIGHT_MINT if i==n else UI.NIGHT_LINE,3))
	game.property_manager.property_owners.clear()
	game.building_manager.building_levels.clear()
	for p in game.player_manager.players: p.owned_properties.clear()
	var player:PlayerData=game.player_manager.players[1]
	player.tile_position=[6,1,1,5,1,7][n]
	match n:
		1:_own(1,3)
		2:_own(1,1)
		4:_own(0,3)
		5:
			_own(1,3)
			_own(1,6)
			_own(0,37)
	_refresh()

func _own(seat:int,id:int) -> void:
	game.property_manager.property_owners[id]=seat
	game.player_manager.players[seat].add_property(id)

func _refresh() -> void:
	level.text="Độ khó   ·   "+Styles.LEVELS[bot.difficulty]
	wallet.text="$%d"%money
	var p:PlayerData=game.player_manager.players[1]
	p.money=money
	for i in 6:
		game.player_manager.offline_bot_styles[0]=i
		bot.last_reason="Không đủ tiền mua"
		if selected==2:
			var count:=bot.build_count(p)
			decisions[i].text="Xây %d nhà"%count if count else "Chờ"
		elif selected==5:
			var options:Array[int]=[1,5,6,39]
			var id:=bot.select_target(p,options,false,"teleport")
			decisions[i].text="Ô %d  ·  %s"%[id,BoardDataManager.get_tile(id).name]
			bot.last_reason={1:"Có cơ hội hoàn thành nhóm xanh lá",5:"Có cơ hội mua bến xe",6:"Đất của mình, có thể giữ tiền",39:"Có cơ hội chặn nhóm nâu"}[id]
		else:
			decisions[i].text="Mua" if bot.wants_purchase(p) else "Bỏ qua"
		why[i].text=bot.last_reason
		decisions[i].add_theme_color_override("font_color",UI.NIGHT_MUTED if decisions[i].text in ["Chờ","Bỏ qua"] else UI.NIGHT_MINT)

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode>=KEY_1 and event.keycode<=KEY_6: choose(event.keycode-KEY_1)
	elif event.keycode==KEY_D: _cycle()
	elif event.keycode in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]: _adjust(50)
	elif event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT]: _adjust(-50)
	else: return
	get_viewport().set_input_as_handled()
