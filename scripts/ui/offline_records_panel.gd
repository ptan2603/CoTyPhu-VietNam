extends Control
const Rules = preload("res://scripts/core/match_rules.gd")
signal closed

const UI = preload("res://scripts/ui/ui_theme.gd")
const Records = preload("res://scripts/core/offline_records.gd")
const League = preload("res://scripts/core/league.gd")
const Chart = preload("res://scripts/ui/wealth_chart.gd")
const Catalog = preload("res://scripts/pho_hoi/catalog.gd")
const GOLD := Color("#f7c472")
const MINT := Color("#7ce0c6")
const SOFT := Color("#bcd0d9")
const FIELD := Color("#14242f")
const Highlights := preload("res://scripts/core/match_highlights.gd")
const Seal := preload("res://scripts/ui/medal_seal.gd")
var medal_filter := 0
var medal_page := 0
var deal_filter := -1
var individual_deals := false
var demo := false
const TABS := ["Tổng quan","Xếp hạng","Lịch sử","Thành tích","Hồ sơ & dữ liệu","Giao dịch"]
var book := {}
var mine := ""
var scope := 0
var page := 0
var selected := ""
var history_index := 0
var members: Array = []
var games: Array = []
var frame: PanelContainer
var body: VBoxContainer
var scroll: ScrollContainer
var tabs: Array[Button] = []
var modes: OptionButton
var profile_name: LineEdit
var status: Label
var dialog: FileDialog

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UI.night()
	if not demo:
		mine = League.my_key()
		book = League.load_book()
	if not book.get("matches",[]).is_empty():
		scope = int(book.matches[0].scope)
	frame = PanelContainer.new()
	add_child(frame)
	frame.add_theme_stylebox_override("panel",UI.night_panel(Color("#0e1b25"),24,Color("#627577"),26))
	var box := _col(frame,16)
	var head := _row(box,16)
	_text(head,"DỮ LIỆU MẪU" if demo else "PHỐ HỘI",23,GOLD)
	_text(head,"Thống kê & xếp hạng",32,UI.NIGHT_TEXT,true)
	modes = OptionButton.new()
	for item in League.SCOPES:
		modes.add_item(item)
	modes.custom_minimum_size.x = 214
	modes.select(scope)
	modes.item_selected.connect(_change_scope)
	head.add_child(modes)
	_button(head,"Quay lại",func(): closed.emit())
	var nav := _row(box,12)
	for i in TABS.size():
		var b := _button(nav,TABS[i],_page.bind(i))
		tabs.append(b)
		if demo and i==4: b.hide()
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.follow_focus = true
	box.add_child(scroll)
	body = _col(scroll,13)
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	status = _text(box,"",17,SOFT)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	resized.connect(_fit)
	_fit()
	_change_scope(scope)

func _fit() -> void:
	var dims := Vector2(1420,926)
	var ratio := clampf(minf((size.x-28)/dims.x,(size.y-24)/dims.y),0.1,1.12)
	frame.size = dims
	frame.scale = Vector2.ONE * ratio
	frame.position = (size - frame.size * ratio) * 0.5

func _col(parent: Node, gap: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	parent.add_child(v)
	return v

func _row(parent: Node, gap: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation",gap)
	parent.add_child(h)
	return h

func _card(parent: Node, tone := FIELD) -> VBoxContainer:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel",UI.night_panel(tone,14,Color("#2b4550"),15))
	parent.add_child(tile)
	return _col(tile,7)

func _text(parent: Node, value: String, px: int = 20, tone := UI.NIGHT_TEXT, stretch: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tone)
	if stretch:
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = value
	parent.add_child(l)
	return l

func _button(parent: Node, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 46
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _duration(sec: int) -> String:
	return "%02d:%02d:%02d" % [floori(sec / 3600.0), floori(sec / 60.0) % 60, sec % 60]

func _stamp(utc: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(utc + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d/%02d/%04d   %02d:%02d" % [d.day,d.month,d.year,d.hour,d.minute]

func _tag(r: Dictionary) -> String:
	return str(r.name) + ("  ·  Bạn" if r.key == mine else ("  ·  " + str(r.key).left(5) if not r.bot else ""))

func _change_scope(value: int) -> void:
	scope = value
	modes.select(scope)
	selected = mine
	history_index = 0
	medal_page = 0
	individual_deals = false
	games = book.get("matches",[]).filter(func(e): return e.scope == scope)
	members = League.table(games,scope)
	_page(page)

func _page(index: int) -> void:
	page = index
	modes.visible = page != 4
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	for i in tabs.size():
		var b := tabs[i]
		for state in ["normal","hover","pressed"]:
			b.remove_theme_stylebox_override(state)
		for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
			b.remove_theme_color_override(key)
		if i == page:
			UI.night_action(b)
	scroll.scroll_vertical = 0
	status.text = "Lưu trên máy này    •    %d trận %s đã kết thúc    •    Chỉ tính kết quả chi tiết từ v2.3.0" % [games.size(),League.SCOPES[scope]]
	if book.is_empty():
		status.text = "Không đọc được tệp thống kê và bản dự phòng. Dữ liệu cũ được giữ nguyên."
	if demo:
		status.text = "Dữ liệu minh họa   •   1–3 đổi chế độ    /    A thành tích    /    G giao dịch    /    L lịch sử    /    F8 dừng"
	if page == 4:
		if demo: return
		_profile()
		return
	if games.is_empty():
		if page == 3:
			_medals({})
			return
		var empty := _card(body)
		var portraits := _row(empty,12)
		portraits.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in [1,0,7]:
			portraits.add_child(Catalog.portrait(i,112))
		_text(empty,"Chưa có trận %s hoàn tất" % League.SCOPES[scope],28,GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text(empty,"Chơi hết một trận hoặc nhập tệp kết quả của nhóm. Lịch sử Offline cũ nằm trong Hồ sơ & dữ liệu.",20,SOFT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if not demo: _button(empty,"Mở hồ sơ & dữ liệu",_page.bind(4)).size_flags_horizontal = SIZE_SHRINK_CENTER
		return
	if page == 1:
		_ranking()
	elif page == 2:
		_history()
	elif page == 5:
		_transactions(false)
	else:
		var current := _person()
		if page == 0:
			_overview(current)
		else:
			_medals(current)

func _person() -> Dictionary:
	var who := 0
	for i in members.size():
		if members[i].key == selected:
			who = i
			break
	var r: Dictionary = members[who]
	selected = r.key
	var line := _row(body,16)
	line.add_child(Catalog.portrait(r.face,64))
	var selector := OptionButton.new()
	selector.fit_to_longest_item = false
	selector.custom_minimum_size.x = 402
	selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for person in members:
		selector.add_item(_tag(person))
	selector.select(who)
	selector.item_selected.connect(_pick)
	line.add_child(selector)
	_text(line,"Hạng %d   /   %d" % [r.place,members.size()],21,GOLD,true)
	_text(line,"Chuỗi thắng tốt nhất    %d" % r.streak,20,MINT)
	return r

func _pick(index: int) -> void:
	medal_page=0
	selected = members[index].key
	_page(page if page != 1 else 0)

func _tiles(parent: Container, pairs: Array) -> void:
	var line := _row(parent,10)
	for pair in pairs:
		var tile := _card(line)
		_text(tile,str(pair[0]),18,SOFT)
		_text(tile,str(pair[1]),27,pair[2] if pair.size()>2 else UI.NIGHT_TEXT,true)

func _overview(r: Dictionary) -> void:
	_tiles(body,[["Số trận",r.played],["Thắng",r.wins,MINT],["Hòa hạng nhất",r.ties],["Thua",r.losses],["Tỷ lệ thắng","%.1f%%" % r.rate,GOLD],["Thời gian",_duration(r.seconds)]])
	var columns := _row(body,14)
	var sets := [
		["TÀI CHÍNH",["Cao nhất cuối trận","$%d"%r.best],["Trung bình cuối trận","$%d"%roundi(float(r.capital)/r.played)],["Thu tiền thuê","$%d"%r.rent_received],["Trả tiền thuê","$%d"%r.rent_paid],["Thuế đã đóng","$%d"%r.tax_paid]],
		["XÂY DỰNG",["Cấp đã xây",r.built],["Khách sạn đã xây",r.hotels_built],["Tài sản cuối các trận",r.lots],["Tổ chức lễ hội",r.festivals],["Tài sản thanh lý",r.liquidated]],
		["LƯỢT CHƠI",["Tung xúc xắc",r.dice_rolls],["Tung đôi",r.doubles],["Vào tù",r.jail_entries],["Phá sản",r.out],["Đang thắng liên tiếp",r.run]]]
	for group in sets:
		var box := _card(columns)
		_text(box,group[0],18,MINT)
		for pair in group.slice(1):
			var row := _row(box)
			_text(row,str(pair[0]),19,SOFT,true)
			_text(row,str(pair[1]),20)
	var recent := _card(body)
	_text(recent,"PHONG ĐỘ GẦN ĐÂY   •   MỚI NHẤT Ở BÊN TRÁI",17,GOLD)
	var strip := _row(recent)
	for i in games.size():
		for row in games[i].rows:
			if row.key != r.key:
				continue
			var b := _button(strip,"#%d   $%d"%[row.rank,row.total],_open_history.bind(i))
			b.tooltip_text = _stamp(games[i].ended)
			b.add_theme_color_override("font_color",MINT if row.rank == 1 else SOFT)
		if strip.get_child_count() >= 6:
			break
	_text(recent,"Chọn một trận để xem biểu đồ tài sản và kết quả từng người.",17,SOFT)

func _filter_medals(value: int) -> void:
	medal_filter = value
	_medal_page(0)

func _medal_page(value: int) -> void:
	medal_page = value
	_page(3)

func _linked_match(key: String) -> void:
	for i in games.size():
		if games[i].id==key:
			_open_history(i)
			return

func _medals(r: Dictionary) -> void:
	var unlocked: Dictionary = r.get("unlocks",{})
	var line := _row(body)
	_text(line,"%d / %d   HUY HIỆU" % [unlocked.size(),League.MEDALS.size()],21,GOLD,true)
	var subset := []
	for i in League.MEDALS.size():
		if medal_filter==0 or (medal_filter==1 and unlocked.has(i)) or (medal_filter==2 and not unlocked.has(i)):
			subset.append(i)
	for i in 3:
		var tab := _button(line,["Tất cả","Đã đạt","Đang theo đuổi"][i],_filter_medals.bind(i))
		if medal_filter==i: UI.night_action(tab)
	var pages := maxi(1,ceili(subset.size()/6.0))
	medal_page = clampi(medal_page,0,pages-1)
	_button(line,"‹",_medal_page.bind(medal_page-1)).disabled=medal_page==0
	_text(line,"%d / %d" % [medal_page+1,pages],18,SOFT)
	_button(line,"›",_medal_page.bind(medal_page+1)).disabled=medal_page+1>=pages
	if subset.is_empty():
		_text(body,"Bạn đã đạt đủ các mốc." if medal_filter==2 else "Chưa có huy hiệu ở chế độ này.",21,SOFT)
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",12)
	body.add_child(grid)
	for i in subset.slice(medal_page*6,medal_page*6+6):
		var rule: Array = League.MEDALS[i]
		var count := int(r.get(rule[2],0))
		var done := unlocked.has(i)
		var card := _card(grid,Color("1b3a3a") if done else FIELD)
		card.custom_minimum_size.y=111
		var row := _row(card,15)
		row.add_child(Seal.new(i,done))
		var box := _col(row,5)
		box.size_flags_horizontal=SIZE_EXPAND_FILL
		var head := _row(box)
		_text(head,rule[0],22,GOLD if done else UI.NIGHT_TEXT,true)
		_text(head,"Đã đạt" if done else ("×%s / ×6"%str(count/10.0) if i==12 else "%d / %d"%[count,rule[3]]),18,MINT if done else SOFT)
		var caption: String = rule[1]+("   ·   %d"%rule[3] if i<8 else "")
		_text(box,caption,18,SOFT,true)
		if done:
			var link := _button(box,"Xem trận    •    "+_stamp(int(unlocked[i].ended)),_linked_match.bind(unlocked[i].id))
			link.custom_minimum_size.y=33
			link.add_theme_font_size_override("font_size",16)
			link.add_theme_color_override("font_color",MINT)
		else:
			var bar := ProgressBar.new()
			bar.custom_minimum_size.y = 11
			bar.show_percentage = false
			bar.max_value = rule[3]
			bar.value = count
			bar.add_theme_stylebox_override("background",UI.night_panel(UI.NIGHT_BG,5,Color.TRANSPARENT,0))
			bar.add_theme_stylebox_override("fill",UI.night_panel(MINT,5,Color.TRANSPARENT,0))
			box.add_child(bar)
	_text(body,"Mốc được tính riêng theo chế độ. Chọn ngày đạt để xem lại kết quả trận đó.",17,SOFT)

func _deals_filter(value: int) -> void:
	deal_filter = value
	_page(page)

func _open_deals(idx: int) -> void:
	history_index=idx
	individual_deals=true
	_page(2)

func _transactions(single: bool) -> void:
	var line := _row(body)
	_text(line,"GIAO DỊCH LỚN NHẤT   /   "+("TRẬN NÀY" if single else League.SCOPES[scope].to_upper()),20,GOLD,true)
	for i in range(-1,4):
		var filter := _button(line,"Tất cả" if i<0 else Highlights.TYPES[i],_deals_filter.bind(i))
		if deal_filter==i: UI.night_action(filter)
	var source := [games[history_index]] if single else games
	var top := Highlights.best(source,deal_filter)
	if top.is_empty():
		var empty := _card(body)
		var old: bool = single and not games[history_index].has("highlights")
		_text(empty,"Bản cũ chưa ghi từng khoản giao dịch." if old else "Chưa ghi nhận giao dịch phù hợp.",23,GOLD)
		_text(empty,"Từ v3.6, chủ phòng hoặc máy chơi Offline ghi các khoản thực trả trong trận.",18,SOFT)
	for k in top.size():
		var idx := int(top[k][0])
		var d: Array = top[k][1]
		var e: Dictionary = source[idx]
		var box := _card(body,Color("1c3c40") if k==0 else FIELD)
		var row := _row(box,16)
		_text(row,"#%d"%(k+1),23,GOLD).custom_minimum_size.x=45
		var amount := _text(row,"$%d"%int(d[5]),24,GOLD if k==0 else MINT)
		amount.custom_minimum_size.x=136
		var detail := _col(row,3)
		detail.size_flags_horizontal=SIZE_EXPAND_FILL
		_text(detail,Highlights.describe(e,d),20,UI.NIGHT_TEXT,true)
		_text(detail,"%s   /   %s   •   %s   •   %s"%[Highlights.TYPES[int(d[0])],Highlights.place(e),Rules.NAMES[int(e.mode)],_stamp(int(e.ended))],17,SOFT,true)
		if not single: _button(row,"Xem trận",_open_deals.bind(idx))
	var help := "Tối đa 5 khoản cao nhất cho mỗi bộ lọc. Thanh lý được tính riêng từng tài sản."
	if single and games[history_index].get("highlights",{}).get("partial",false):
		help = "Trận này mở từ bản lưu cũ. Chỉ có giao dịch kể từ lúc tiếp tục bằng v3.6."
	_text(body,help,17,SOFT)

func _ranking() -> void:
	_text(body,"Xếp theo số trận thắng, sau đó đến tỷ lệ thắng và tổng tài sản cao nhất khi kết thúc trận. Hòa hạng nhất tính riêng.",18,SOFT)
	if scope == 1:
		_text(body,"Khách Offline được tính theo ghế trên từng máy. Người dùng chung ghế sẽ chung thống kê.",18,GOLD)
	var header := _row(body)
	_text(header,"HẠNG",17,MINT).custom_minimum_size.x=82
	_text(header,"NGƯỜI CHƠI",17,MINT,true)
	for value in ["TRẬN","THẮNG","HÒA","THUA","TỶ LỆ","CAO NHẤT"]:
		var l := _text(header,value,17,MINT)
		l.custom_minimum_size.x = 132
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in members.size():
		var r: Dictionary = members[i]
		var line := _row(body)
		var tone := GOLD if r.place == 1 else UI.NIGHT_TEXT
		_text(line,"#%d"%r.place,25,tone).custom_minimum_size.x = 82
		var b := _button(line,_tag(r),_pick.bind(i))
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = Catalog.FACES[int(r.face)]
		b.add_theme_constant_override("icon_max_width",40)
		b.tooltip_text = _tag(r)
		for value in [r.played,r.wins,r.ties,r.losses,"%.1f%%"%r.rate,"$%d"%r.best]:
			var cell := _text(line,str(value),21,tone)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.custom_minimum_size.x = 132

func _open_history(idx: int) -> void:
	history_index = idx
	individual_deals = false
	_page(2)

func _history() -> void:
	var entry: Dictionary = games[history_index]
	var head := _row(body)
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	for item in games:
		picker.add_item("%s   •   %s   •   %s   •   %d vòng   •   %s" % [_stamp(item.ended),Highlights.place(item),Rules.NAMES[int(item.mode)],item.rounds,_duration(item.seconds)])
	picker.select(history_index)
	picker.item_selected.connect(_open_deals if individual_deals else _open_history)
	head.add_child(picker)
	_button(head,"Biểu đồ & kết quả" if individual_deals else "Giao dịch",_open_history.bind(history_index) if individual_deals else _open_deals.bind(history_index))
	var navigate := _open_deals if individual_deals else _open_history
	_button(head,"Mới hơn",navigate.bind(history_index-1)).disabled = history_index==0
	_button(head,"Cũ hơn",navigate.bind(history_index+1)).disabled = history_index+1==games.size()
	if individual_deals:
		_transactions(true)
		return
	var plot := _card(body)
	_text(plot,"TỔNG TÀI SẢN   •   Chọn nhân vật và rê chuột lên biểu đồ để xem từng vòng",18,GOLD)
	Chart.add_to(plot,entry)
	var reasons := Rules.REASONS
	_text(body,"KẾT QUẢ    /    " + str(reasons[entry.reason]),18,MINT)
	for row in entry.rows:
		var line := _row(body,14)
		line.add_child(Catalog.portrait(row.face,40))
		_text(line,"#%d   %s"%[row.rank,_tag(row)],19,GOLD if row.rank==1 else UI.NIGHT_TEXT,true)
		_text(line,"Phá sản" if row.out else "$%d"%row.total,20,MINT).custom_minimum_size.x = 120
		_text(line,"Thuê +$%d / −$%d    •    Xây %d    •    Tù %d    •    Đôi %d/%d" % [row.stats.rent_received,row.stats.rent_paid,row.stats.built,row.stats.jail_entries,row.stats.doubles,row.stats.dice_rolls],18,SOFT).custom_minimum_size.x = 625

func _profile() -> void:
	var old := Records.load_records()
	var edit := _row(body)
	_text(edit,"Tên ghế 1 Offline",20,GOLD)
	profile_name = LineEdit.new()
	profile_name.placeholder_text = "Người chơi 1"
	profile_name.max_length = 24
	profile_name.text = old.profile_name
	profile_name.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.add_child(profile_name)
	profile_name.text_submitted.connect(func(_s): _save_profile())
	_button(edit,"Lưu tên",_save_profile)
	_text(edit,"Mã thống kê   " + mine.left(8),18,SOFT)
	var tools := _card(body)
	var line := _row(tools)
	_text(line,"Dữ liệu chi tiết từ v2.3.0   •   %d trận"%book.get("matches",[]).size(),21,MINT,true)
	_button(line,"Xuất JSON",_file.bind(true))
	_button(line,"Nhập JSON",_file.bind(false))
	_text(tools,"Chứa tên, mã thống kê và kết quả cả ba chế độ. Nhập chỉ bổ sung trận mới. Chỉ mở tệp từ người bạn tin tưởng.",17,SOFT)
	_text(body,"HỒ SƠ OFFLINE TRÊN MÁY    •    GỒM CẢ TRẬN CŨ VÀ TRẬN ĐẤU MÁY",18,GOLD)
	var s := Records.stats_summary(old)
	_tiles(body,[["Tổng trận",s.played],["Thắng",s.wins],["Hòa hạng nhất",s.ties],["Thua",s.losses],["Tỷ lệ thắng","%.1f%%"%s.win_rate]])
	_text(body,"30 TRẬN OFFLINE GẦN NHẤT    •    Lưu riêng trên máy, không nằm trong tệp trao đổi",17,SOFT)
	for match_item in old.history:
		var card := _card(body)
		_text(card,"%s   •   %s   •   Vòng %d   •   %s"%[_stamp(match_item.get("ended_at",0)),match_item.get("mode",""),match_item.get("rounds",0),_duration(match_item.get("duration",0))],19,GOLD)
		for r in match_item.players:
			var tag := " (Bạn)" if r.get("profile")==Records.PROFILE_ID else (" (Máy)" if r.get("bot",false) else "")
			_text(card,"#%d   %s%s    •    %s" % [r.get("rank",0),r.get("name",""),tag,"Phá sản" if r.get("bankrupt",false) else "$%d"%r.get("total",0)],18,SOFT)
	status.text = "Tên mới áp dụng cho ván Offline tiếp theo. Tên Online được đặt trong phòng chờ."

func _save_profile() -> void:
	var cleaned := Records.clean_name(profile_name.text)
	if Records.save_profile(cleaned)==OK:
		profile_name.text = cleaned
		status.text = "Đã lưu tên cho trận Offline tiếp theo."
	else:
		status.text = "Chưa lưu được. Hãy kiểm tra tên và quyền ghi tệp."

func _file(exporting: bool) -> void:
	if is_instance_valid(dialog):
		return
	dialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	dialog.title = "Xuất lịch sử v2.3" if exporting else "Nhập và gộp lịch sử v2.3"
	dialog.add_filter("*.json","Thống kê Phố Hội")
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if exporting:
		dialog.current_file = "PhoHoi_" + Time.get_date_string_from_system() + ".json"
	add_child(dialog)
	dialog.file_selected.connect(_selected_file.bind(exporting))
	dialog.canceled.connect(_close_picker)
	dialog.popup_centered_ratio(0.74)

func _close_picker() -> void:
	if is_instance_valid(dialog):
		dialog.queue_free()
		dialog = null

func _selected_file(path: String, exporting: bool) -> void:
	_close_picker()
	if exporting:
		status.text = "Đã xuất tệp " + path.get_file() if League.export_file(path)==OK else "Không xuất được. Hãy chọn tệp JSON bên ngoài thư mục dữ liệu game."
		return
	var n := League.import_file(path)
	if n < 0:
		status.text = "Không nhập được. Kiểm tra định dạng, dung lượng tệp và quyền ghi."
		return
	book = League.load_book()
	_change_scope(scope)
	status.text = "Đã thêm %d trận. Những trận trùng mã đã được bỏ qua." % n
