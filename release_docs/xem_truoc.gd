extends "res://scripts/ui/main_menu.gd"
# Editor-only preview. Sample rows are never passed to storage or networking.
class SampleList extends "res://scripts/ui/save_browser.gd":
	func _rows() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		var names := ["Tân", "An", "Minh", "Hà", "Linh", "Huy"]
		var actors := [6,5,4,7,2,1]
		for n in 3:
			var seats := 6-n*2
			var people := []
			var roster := []
			for i in seats:
				people.append({"money":475+i*257+n*108,"tile_position":(3+i*7+n*5)%40,"player_name":names[i],"is_bankrupt":false})
				roster.append({"character_id":actors[i],"color_index":i})
			var owned := {}
			var built := {}
			for i in [1,3,6,8,9,11,13,14,16,18,21,23,24,26,27,29,31,34,37,39]:
				owned[i] = (i+n)%seats
				built[i] = (i+n)%5
			var state := {"mode":n%2,"time_limit_minutes":60,"turn":(12-n*3)*seats+2,"round":13-n*3,"elapsed_seconds":2410-n*504,
				"players":people,"owners":owned,"buildings":built,"active_player_id":1,"characters":actors}
			var payload := {"snapshot":state,"roster":roster} if online else state
			var titles := ["Phố Hội cùng bạn","Hẹn tối thứ bảy","Đấu đôi"] if online else ["Sài Gòn cuối tuần","Gia đình","Ván đấu nhanh"]
			result.append({"title":titles[n],"data":payload,"stamp":int(Time.get_unix_time_from_system()*1000000)-n*4200000000,
				"id":str(n),"auto":n==1,"online":online,"backup":false,"picture":PackedByteArray()})
		return result

	func _prompt(_kind: String) -> void:
		notice.text = "Bản xem trước chỉ dùng dữ liệu mẫu. Nhấn F5 để chơi và quản lý trận thật."

	func _resume() -> void:
		_prompt("")

func _ready() -> void:
	super()
	_demo()
	for btn in home.shelf.get_children():
		if btn is Button and btn != home.save_button:
			for connection in btn.pressed.get_connections():
				btn.pressed.disconnect(connection.callable)
			btn.pressed.connect(open_saves)

func _demo() -> void:
	home.recent_title.text = "Tiếp tục trận gần nhất"
	home.recent_info.text = "Offline   ·   Vòng 13   ·   Sài Gòn cuối tuần"
	home.note.text = "XEM TRƯỚC    •    Chọn Trận đã lưu để xem dữ liệu mẫu"
	home.profile.text = "Xin chào, Tân"

func open_saves() -> void:
	if is_instance_valid(browser): return
	browser = SampleList.new()
	menu_scroll.hide()
	browser.closed.connect(func():
		browser = null
		menu_scroll.show()
		home.save_button.grab_focus())
	add_child(browser)
	browser.notice.text = "Dữ liệu mẫu    •    Thử chọn Offline, Online hoặc một trận khác trong danh sách."
