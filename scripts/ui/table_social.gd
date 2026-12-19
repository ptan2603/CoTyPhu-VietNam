extends Control
# Presentation only. NetworkManager validates, rate limits and assigns the sender.
const Palette = preload("res://scripts/ui/reaction_palette.gd")
const Bubble = preload("res://scripts/ui/reaction_bubble.gd")
const MAX_LIVE := 3
var hud: Control
var game: Node
var trigger: Button
var palette: Palette
var live: Array[Bubble] = []
var local_next := {}
var opened_by := -1
var reader: Control

func attach(parent:Control,source:Node) -> void:
	hud = parent
	game = source
	parent.add_child(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	trigger = hud._tool("Biểu cảm","E   •   Biểu cảm và câu nhanh","M22 12 A10 10 0 1 1 2 12 A10 10 0 1 1 22 12 M8 9v1 M16 9v1 M7 14Q12 21 17 14")
	trigger.focus_mode = FOCUS_NONE
	trigger.pressed.connect(toggle)
	trigger.hide()
	resized.connect(_fit)

func _seat() -> int:
	if NetworkManager.match_started:
		if not NetworkManager.local_registered() or not NetworkManager.turn_test_ready: return -1
		return int(NetworkManager.match_seats.get(multiplayer.get_unique_id(),-1))
	if game.is_offline_bot_turn(): return -1
	return game.player_manager.active_player_index

func _fit() -> void:
	if not palette: return
	var k := minf(size.x/1410.0,size.y/884.0)
	palette.scale = Vector2.ONE*k
	palette.position = ((size-Palette.EXTENT*k)*0.5).round()

func _clear() -> bool:
	if not hud.top_bar.is_visible_in_tree() or hud.showing_dice or game.is_room_chat_open() or game.is_opening_draw(): return false
	if game.pause_menu.visible or game.game_over_panel.visible or NetworkManager.recovery_blocks_gameplay(): return false
	if not is_instance_valid(game.gameplay_feedback) or game.gameplay_feedback.feed.history.visible: return false
	if not is_instance_valid(reader): reader = hud.get_node_or_null("TileReader")
	return opened_by>=0 or not (reader and reader.visible)

func toggle() -> void:
	if opened_by>=0:
		close()
		return
	if not trigger.is_visible_in_tree() or not _clear(): return
	var seat := _seat()
	if seat<0: return
	if not palette:
		palette = Palette.new()
		add_child(palette)
		palette.chosen.connect(send)
		palette.closed.connect(close)
		palette.z_index = 4
		_fit()
	opened_by = seat
	var who:String = game.player_manager.players[seat].player_name
	palette.title.text = "Biểu cảm    /    "+who
	palette.hint = "1 – 8   Biểu cảm     •     Shift + 1 – 8   Câu nhanh     •     Đồng hồ vẫn chạy"
	palette.lock_for(wait_ms(seat))
	palette.show()

func close() -> void:
	opened_by = -1
	if palette: palette.hide()

func handle(e: InputEvent) -> bool:
	if opened_by>=0 and e is InputEventMouseButton and e.pressed:
		if not palette.get_global_rect().has_point(e.position) and not trigger.get_global_rect().has_point(e.position):
			close()
		return false
	if not e is InputEventKey or not e.pressed or e.echo: return false
	if opened_by>=0 and e.keycode==KEY_ESCAPE:
		close()
		return true
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or not trigger.is_visible_in_tree(): return false
	if e.keycode==KEY_E and not (e.ctrl_pressed or e.alt_pressed or e.meta_pressed):
		toggle()
		return true
	return opened_by>=0 and palette.shortcut(e)

func wait_ms(seat:int) -> int:
	if NetworkManager.match_started: return NetworkManager.social_wait_ms()
	return maxi(0,int(local_next.get(seat,0))-Time.get_ticks_msec())

func send(kind:int,index:int) -> void:
	var seat := _seat()
	if opened_by<0 or seat!=opened_by or not _clear():
		close()
		return
	if wait_ms(seat)>0 or kind not in [1,2]: return
	var lines := NetworkManager.SOCIAL_EMOTES if kind==2 else NetworkManager.SOCIAL_PRESETS
	if index<0 or index>=lines.size(): return
	if NetworkManager.match_started:
		if not NetworkManager.submit_social(kind,str(index)):
			close()
			game.gameplay_feedback.notice("Chưa thể gửi. Thử lại sau nhé.",Palette.MINT,1.4)
			return
	else:
		local_next[seat] = Time.get_ticks_msec()+NetworkManager.SOCIAL_COOLDOWN_MS
		pop(seat,kind,lines[index])
	close()

func receive(row:Dictionary) -> void:
	if not NetworkManager.match_started or NetworkManager.recovery_blocks_gameplay(): return
	var seat := int(NetworkManager.match_seats.get(int(row.peer_id),-1))
	pop(seat,int(row.kind),str(row.text))

func pop(seat:int,kind:int,line:String) -> void:
	if seat<0 or seat>=game.player_manager.tokens.size() or line.is_empty(): return
	var setting := int(Engine.get_meta("ctp_social_mode",0))
	if setting==2 or (kind==0 and not Engine.get_meta("ctp_social_text",true)): return
	var token:PlayerToken = game.player_manager.tokens[seat]
	if not token.is_visible_in_tree() or game.game_over_panel.visible: return
	var data:PlayerData = game.player_manager.players[seat]
	for previous in live.duplicate():
		if previous.seat==seat: _drop(previous)
	if live.size()>=MAX_LIVE: _drop(live.front())
	var bubble := Bubble.new()
	add_child(bubble)
	bubble.hide()
	var animated := setting==0 and bool(Engine.get_meta("ctp_night_fx",true))
	bubble.setup(seat,data.player_name,data.player_color,kind,line,animated)
	live.append(bubble)
	if animated and not token.travelling: token.actor.greet(Bubble.sticker(kind,line))

func _drop(b:Bubble) -> void:
	live.erase(b)
	b.hide()
	b.queue_free()

func _process(delta:float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(hud.top_bar): return
	var off := int(Engine.get_meta("ctp_social_mode",0))==2
	var can_show := _clear()
	var seat := _seat() if can_show else -1
	trigger.visible = seat>=0 and (not off or NetworkManager.match_started)
	if opened_by>=0:
		if not trigger.visible or seat!=opened_by: close()
		else: palette.lock_for(wait_ms(seat))
	if live.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	var k := minf(size.x/1580.0,size.y/920.0)
	var occupied: Array[Rect2] = []
	var toast:Control = game.gameplay_feedback.feed.toast
	if toast.is_visible_in_tree(): occupied.append(toast.get_global_rect())
	var ribbon := hud.get_node_or_null("CityRibbon") as Control
	if ribbon and ribbon.is_visible_in_tree(): occupied.append(ribbon.get_global_rect())
	for i in range(live.size()-1,-1,-1):
		var b := live[i]
		if off or b.elapsed>=b.lifetime or b.seat>=game.player_manager.tokens.size() or NetworkManager.recovery_blocks_gameplay():
			_drop(b)
			continue
		var token:PlayerToken = game.player_manager.tokens[b.seat]
		b.step(delta)
		b.visible = can_show and opened_by<0 and cam!=null and token.is_visible_in_tree()
		if not b.visible: continue
		var anchor := cam.unproject_position(token.number_label.global_position)
		var dim := b.size*k
		var gap := 27.0*k
		var below := anchor.y<dim.y+gap+70*k
		var top := anchor.y+(112*k if below else -dim.y-gap)
		if b.animated: top += 13*k*(1.0-smoothstep(0,0.22,b.elapsed))
		var pos := Vector2(clampf(anchor.x-dim.x*0.5,10*k,size.x-dim.x-10*k),top)
		var area := _free_area(Rect2(pos,dim),occupied,k,anchor.y)
		if area.size==Vector2.ZERO:
			b.hide()
			continue
		b.scale = Vector2.ONE*k
		b.position = area.position.round()
		b.point_to((anchor.x-b.position.x)/k,b.position.y>anchor.y)
		occupied.append(area)

# Prefer the nearest free spot on the same side of the token. If all spots
# are taken, a transient bubble yields to the action/turn information.
func _free_area(preferred:Rect2,occupied:Array[Rect2],k:float,anchor_y:float) -> Rect2:
	var low := 73*k
	var high := size.y-preferred.size.y-85*k
	var choices: Array[Vector2] = [preferred.position]
	var margin := 15*k
	for other in occupied:
		choices.append(Vector2(preferred.position.x,other.position.y-preferred.size.y-margin-2))
		choices.append(Vector2(preferred.position.x,other.end.y+margin+2))
		choices.append(Vector2(other.position.x-preferred.size.x-margin-2,preferred.position.y))
		choices.append(Vector2(other.end.x+margin+2,preferred.position.y))
	var best := Rect2()
	var score := INF
	for point in choices:
		point.y = clampf(point.y,low,high)
		point.x = clampf(point.x,10*k,size.x-preferred.size.x-10*k)
		var option := Rect2(point,preferred.size)
		if option.end.y>anchor_y-13*k and option.position.y<anchor_y+94*k: continue
		var valid := true
		for other in occupied:
			if option.intersects(other.grow(margin)):
				valid = false
				break
		var cost := absf(point.y-preferred.position.y)+1.15*absf(point.x-preferred.position.x)
		if valid and cost<score:
			best = option
			score = cost
			if cost==0.0: break
	return best
