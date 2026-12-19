extends "res://scripts/ui/foyer_layout.gd"

signal chosen(cmd:String)
const STATES := {
	"idle":["Kiểm tra phiên bản","Kết nối với GitHub để tìm bản Windows mới nhất.","Kiểm tra ngay"],
	"checking":["Đang kiểm tra","Bạn có thể đóng cửa sổ này và chơi ngay.",""],
	"current":["Bạn đã cập nhật","Bạn đang dùng bản mới nhất hoặc mới hơn bản phát hành công khai.","Kiểm tra lại"],
	"found":["Có bản mới","Bạn có thể chơi tiếp và cập nhật sau khi kết thúc trận.","Tải bản mới"],
	"loading":["Đang tải bản mới","Bạn có thể hủy tải bất cứ lúc nào. Bản đang chơi vẫn được giữ lại.","Hủy tải"],
	"verify":["Đang xác minh","Đang kiểm tra SHA-256, chữ ký phát hành và từng tệp trong gói.",""],
	"ready":["Sẵn sàng cài đặt","Game sẽ mở bản mới và chờ màn hình chính tải xong trước khi chuyển phiên bản.","Cài và mở lại"],
	"boot":["Đang mở game","Đang kiểm tra bản cài đặt. Nếu bản mới không mở được, bạn vẫn có thể chơi bản cũ.",""],
	"back":["Đã giữ bản cũ","Bản mới chưa sẵn sàng. Bạn có thể tiếp tục chơi trên phiên bản hiện tại.","Kiểm tra lại"],
	"error":["Chưa thể cập nhật","Không kết nối được với GitHub. Bạn vẫn có thể chơi bình thường.","Thử lại"],
	"manual":["Cài đặt thủ công","Tự cập nhật dành cho bản Windows đã đóng gói. Hãy tải ZIP Windows từ trang phát hành.","Mở GitHub"]
}
var status:Label
var desc:Label
var latest:Label
var badge:Label
var notes:RichTextLabel
var meter:ProgressBar
var progress:Label
var back:Button
var accept:Button
var hint:Label
var phase:=""

func _ready()->void:
	mount()
	var head:=panel(frame,12,14,1136,80,Color("0E1F2E"))
	panel(head,16,12,56,56,GOLD,GOLD,16)
	var icon:=TextureRect.new()
	icon.texture=preload("res://assets/images/ui/start_lotus_mark.svg")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	place(head,icon,24,20,40,40)
	caption(head,"PHỐ HỘI",90,8,160,64,26,GOLD)
	caption(head,"Cập nhật game",244,8,390,64,26)
	badge=caption(head,"WINDOWS   •   64 BIT",650,8,455,64,17,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var left:=panel(frame,12,110,534,437,Color("122E38"),Color("41636A"),24)
	caption(left,"PHIÊN BẢN ĐANG DÙNG",30,24,430,32,17,MINT)
	caption(left,"v"+str(ProjectSettings.get_setting("application/config/version")),28,57,235,70,46,GOLD)
	latest=caption(left,"",232,65,272,58,25,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	panel(left,30,150,474,1,EDGE,EDGE,0)
	status=caption(left,"",30,173,475,48,30)
	desc=caption(left,"",30,232,475,90,19,DIM)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	meter=ProgressBar.new()
	meter.show_percentage=false
	meter.add_theme_stylebox_override("background",UI.night_panel(Color("0B1A27"),8,EDGE,0))
	meter.add_theme_stylebox_override("fill",UI.night_panel(MINT,8,MINT,0))
	place(left,meter,30,343,474,14)
	progress=caption(left,"",30,366,474,42,18,MINT)
	var right:=panel(frame,562,110,586,437,PAPER,EDGE,24)
	caption(right,"Thông tin phát hành",30,22,520,44,26,GOLD)
	notes=RichTextLabel.new()
	notes.add_theme_font_size_override("normal_font_size",19)
	notes.add_theme_constant_override("line_separation",7)
	notes.selection_enabled=true
	place(right,notes,30,84,528,242)
	panel(right,30,346,526,1,EDGE,EDGE,0)
	caption(right,"GitHub   /   ptan2603  ·  CoTyPhu-VietNam",30,366,525,40,17,MINT)
	var bottom:=panel(frame,12,563,1136,83,Color("0E1F2E"))
	hint=caption(bottom,"Giữ nguyên trận đã lưu và cài đặt cá nhân",22,9,592,65,18,DIM)
	back=action(bottom,"Quay lại",624,14,174,55,func():chosen.emit("close"))
	accept=action(bottom,"Kiểm tra ngay",812,14,302,55,func():chosen.emit(phase),20,"primary")

func render(mode:String,meta:Dictionary={},message:String="")->void:
	phase=mode
	var fields:Array=STATES[mode]
	status.text=fields[0]
	status.modulate=Color("FFBC98") if mode in ["back","error"] else Color.WHITE
	desc.text=message if message!="" else fields[1]
	latest.text="Mới    v"+str(meta.version) if meta.has("version") else ""
	notes.text=str(meta.get("notes","")).strip_edges()
	if notes.text.is_empty():
		notes.text="•  Tìm bản Windows chính thức trên GitHub.\n\n•  Chỉ tải khi bạn đồng ý. Game kiểm tra chữ ký của nhà phát hành trước khi cài.\n\n•  Giữ bản cũ trong máy để có thể mở lại khi cần."
	accept.text=fields[2] if fields[2]!="" else "Vui lòng chờ"
	accept.disabled=fields[2]==""
	back.disabled=mode in ["loading","verify","boot"]
	meter.visible=mode in ["loading","verify","ready","current","checking","boot"]
	meter.indeterminate=mode in ["checking","verify","boot"]
	meter.value=0 if mode=="loading" else 100
	progress.text={"ready":"Đã xác minh chữ ký và nội dung","verify":"Đang kiểm tra từng tệp","current":"Không cần tải thêm","boot":"Đang chờ xác nhận khởi động"}.get(mode,"")
	if mode=="found": progress.text="Gói Windows    •    %.1f MiB"%(meta.bytes/1048576.0)
	if mode=="loading": set_progress(0,meta.bytes)

func set_progress(done:int,total:int)->void:
	meter.value=100.0*done/maxi(1,total)
	progress.text="%.1f / %.1f MiB      •      %d%%"%[done/1048576.0,total/1048576.0,int(meter.value)]

func _unhandled_input(event:InputEvent)->void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not back.disabled: chosen.emit("close")
