extends "res://scripts/ui/foyer_layout.gd"

signal play_requested(index:int)
signal events_requested

const HINTS := [
	"Chọn ô sáng trên bàn. Thử đến ô số 11 để xem tiền thuê hoặc chọn đất trống để mua.",
	"Hai người đang ở ô 1 và ô 11. Xem họ đổi chỗ mà vẫn giữ nguyên số tiền.",
	"Chọn ô số 11 của người chơi 2. So sánh tiền thuê trước và sau khi đóng băng.",
	"Bạn sở hữu một tài sản. Hãy xem số dư sau khi ngân hàng trả cổ tức.",
	"Bạn sẽ đến ô 11 của đối thủ. Vé miễn thuê tự dùng ngay khi có khoản thuê phải trả.",
	"Bạn sẽ đi qua Xuất phát vào dịp Tết. Xem hai lần nhân đôi cộng dồn thế nào.",
	"Bạn sẽ xây thêm một nhà trên ô số 1. So sánh chi phí trước và sau khi giảm giá.",
	"Đối thủ sẽ gây động đất trên ô số 1. Quan sát lá chắn và cấp nhà sau khi thẻ tự dùng."
]
var cards:Array[Dictionary]=[]
var buttons:Array[Button]=[]
var index:=0
var preview:=CardPanel.new()
var hint:Label
var counter:Label
var previous:Button
var following:Button
var back:Button

func setup(manager:Node) -> void:
	var shade:=ColorRect.new()
	shade.color=Color("#06111de6")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mount()
	var top:=panel(frame,0,0,1160,76,Color("#0e1d2a"),EDGE,18)
	caption(top,"PHỐ HỘI",24,0,146,76,24,GOLD)
	caption(top,"Thẻ mới",172,0,226,76,30)
	counter=caption(top,"",670,0,234,76,19,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	back=action(top,"Xem sự kiện",936,13,204,50,events_requested.emit,19)
	var left:=panel(frame,0,92,458,568,Color("#10212e"),EDGE,22)
	left.add_child(preview)
	preview.get_child(0).hide()
	preview.confirm_button.text="Thử trên bàn"
	preview.card_confirmed.connect(_play)
	var box:=panel(frame,476,92,684,568,PAPER,EDGE,22)
	for deck in 2:
		var x:=24+deck*326
		var tint:=CardPanel.CHANCE_LIGHT if deck==0 else MINT
		caption(box,"CƠ HỘI" if deck==0 else "KHÍ VẬN",x+3,12,305,50,21,tint)
		var pool:Array=manager.chance_cards if deck==0 else manager.fortune_cards
		for row in 4:
			var id:=23+row
			var item:Dictionary={}
			for entry in pool:
				if int(entry.id)==id:
					item=entry
					break
			if item.is_empty():
				caption(box,"Cần dữ liệu thẻ v3.1.0",x,64+row*66,304,56,18,UI.NIGHT_DANGER)
				preview.hide()
				return
			var n:=cards.size()
			cards.append(item.duplicate(true))
			var b:=action(box,"%d    %s"%[n+1,item.title],x,64+row*66,310,56,select.bind(n),19)
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			for state in ["normal","hover","pressed"]:
				b.get_theme_stylebox(state).content_margin_left=17
			buttons.append(b)
	var note:=panel(box,24,339,636,118,Color("#0c1c28"),EDGE,15)
	caption(note,"TRÊN BÀN MẪU",18,8,610,29,15,GOLD)
	hint=caption(note,"",18,36,600,71,18)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	previous=action(box,"←   Thẻ trước",24,476,202,50,shift.bind(-1),18)
	following=action(box,"Thẻ sau   →",458,476,202,50,shift.bind(1),18)
	caption(box,"Phím 1 – 8",230,476,224,50,18,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	caption(box,"Esc để quay lại   •   F8 để dừng   •   Không lưu trận mẫu",14,530,656,31,16,DIM,HORIZONTAL_ALIGNMENT_CENTER)
	select(0)

func _play() -> void:
	play_requested.emit(index)

func shift(direction:int) -> void:
	select(posmod(index+direction,8))

func select(n:int) -> void:
	if cards.size()!=8: return
	index=n
	var tint:=CardPanel.CHANCE_LIGHT if n<4 else MINT
	for i in buttons.size():
		var b:=buttons[i]
		var bg:=Color("#573641") if i<4 else Color("#194449")
		var style:=UI.night_panel(bg if i==n else Color("#1c3444"),13,tint if i==n else EDGE,4)
		style.content_margin_left=17
		if i==n: style.set_border_width_all(2)
		b.add_theme_stylebox_override("normal",style)
		b.add_theme_color_override("font_color",tint if i==n else UI.NIGHT_TEXT)
	hint.text=HINTS[n]
	counter.text="Thẻ %02d   /   08"%(n+1)
	preview.show_card("chance" if n<4 else "fortune",cards[n])
	preview.confirm_button.release_focus()
