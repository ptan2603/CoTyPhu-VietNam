extends "res://scripts/ui/update_panel.gd"

func _ready()->void:
	preload("res://scripts/ui/branding.gd").add_background(self)
	super()
	badge.text="MÔ PHỎNG    /    KHÔNG TẢI TỆP"
	hint.text="1–7   Đổi trạng thái      •      F8   Dừng"
	chosen.connect(func(cmd:String):preview({"found":3,"loading":2,"ready":5}.get(cmd,2)))
	preview(2)

func preview(i:int)->void:
	var info:={"version":"4.8.0","bytes":124780544,"notes":"Bản minh họa  •  v4.8.0\n\nĐây là nội dung mẫu để bạn thử giao diện. Khi có bản mới, ghi chú từ GitHub sẽ xuất hiện tại đây.\n\nNhấn 3 để xem tiến độ tải, 4 để xem bước kiểm tra và 5 để xem khi gói đã sẵn sàng."}
	render(["","current","found","loading","verify","ready","back","error"][i],info if i in [2,3,4,5] else {})
	if i==3: set_progress(81212211,info.bytes)

func _input(event:InputEvent)->void:
	if event is InputEventKey and event.pressed and event.keycode>=KEY_1 and event.keycode<=KEY_7:
		preview(event.keycode-KEY_0)
