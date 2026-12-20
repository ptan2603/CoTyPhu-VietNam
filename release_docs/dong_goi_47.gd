extends "res://scripts/ui/foyer_layout.gd"

const Pack = preload("res://release_docs/dong_goi.gd")
var start:Button
var fresh:Button
var refresh:Button
var browse:Button
var report:RichTextLabel
var job:Thread
var version:=str(ProjectSettings.get_setting("application/config/version"))
var needs_export:=false
var path_label:Label

func _ready()->void:
	preload("res://scripts/ui/branding.gd").add_background(self)
	mount()
	var card:=panel(frame,90,42,980,576)
	caption(card,"PHỐ HỘI    /    DÀNH CHO NHÀ PHÁT HÀNH",34,22,912,38,19,MINT)
	caption(card,"Đóng gói Windows  ·  v"+version,34,66,912,52,33,GOLD)
	path_label=caption(card,"",34,128,912,36,18,DIM)
	report=RichTextLabel.new()
	report.selection_enabled=true
	report.add_theme_font_size_override("normal_font_size",19)
	report.add_theme_constant_override("line_separation",6)
	place(card,report,34,185,912,274)
	browse=action(card,"Mở thư mục build",34,484,205,62,_browse,17)
	refresh=action(card,"Kiểm tra lại",250,484,175,62,_check,17)
	fresh=action(card,"Xuất mới và ký",436,484,214,62,_begin.bind(true),18)
	start=action(card,"Ký và tạo ZIP",661,484,285,62,_begin,19,"primary")
	_check()

func _browse()->void:
	var folder:=ProjectSettings.globalize_path("res://build")
	if not DirAccess.dir_exists_absolute(folder):
		folder=ProjectSettings.globalize_path("res://")
	OS.shell_show_in_file_manager(folder,false)

func _check()->void:
	if job!=null: return
	var builder:=Pack.Builder.new()
	var missing:=builder.missing_export()
	needs_export=not missing.is_empty()
	var problem:=builder.preflight()
	path_label.text=ProjectSettings.globalize_path(builder.FOLDER)
	path_label.tooltip_text=path_label.text
	start.disabled=problem!=""
	fresh.visible=not needs_export
	fresh.disabled=start.disabled
	start.text="Xuất Windows và ký" if needs_export else "Ký và tạo ZIP"
	var summary:="Đã có bản xuất. Chọn Xuất mới và ký để tạo v"+version+" trong thư mục riêng. Chỉ chọn Ký và tạo ZIP nếu vừa xuất đúng phiên bản."
	if needs_export:
		summary="Thiếu hoặc không đọc được " + ", ".join(missing) + "."
	report.text=summary+"\n\n"
	if problem!="":
		report.text+=problem+"\n\nSau khi xử lý, nhấn Kiểm tra lại."
	elif needs_export:
		report.text+="Nhấn Xuất Windows và ký để Godot tạo bản Release mới. Nếu thư mục đã có tệp, bản xuất mới được giữ riêng để tránh ghi đè.\n\nNếu đã xuất ở nơi khác, bạn có thể chép cả bộ tệp vào thư mục trên rồi nhấn Kiểm tra lại."
	else:
		report.text+="Gói sẽ được lưu tại build/"+builder.NAME+".zip.\n\nSao lưu khóa riêng release.key ở nơi an toàn. Không gửi khóa cho người chơi hoặc đưa lên GitHub."
	report.scroll_to_line(0)

func _begin(force_export:=false)->void:
	if job!=null or start.disabled or not OS.has_feature("editor"): return
	var builder:=Pack.Builder.new()
	if needs_export!=(not builder.missing_export().is_empty()) or builder.preflight()!="":
		_check()
		return
	start.disabled=true
	fresh.disabled=true
	refresh.disabled=true
	browse.disabled=true
	report.text=("Đang xuất Windows Desktop, ký và kiểm tra ZIP…" if needs_export or force_export else "Đang ký và kiểm tra ZIP…")+"\n\nVui lòng chờ kết quả trước khi bấm F8."
	job=Thread.new()
	var project:=ProjectSettings.globalize_path("res://").trim_suffix("/")
	if job.start(_run.bind(builder,needs_export or force_export,OS.get_executable_path(),project))!=OK:
		job=null
		_unlock()
		report.text="Không bắt đầu được tác vụ. Hãy thử lại hoặc dùng PowerShell theo V2_DOC_TRUOC.txt."

# Return Unicode strings directly to the UI instead of decoding Windows console output.
static func _run(builder:Pack.Builder,do_export:bool,exe:String,project:String)->Dictionary:
	var issue:=""
	if do_export:
		issue=builder.export_release(exe,project)
	if issue=="": issue=builder.package()
	var hash:=""
	if issue=="":
		hash=FileAccess.get_sha256(builder.DEST)
		if hash.is_empty(): issue="Chưa đọc được ZIP sau khi đóng gói. Hãy kiểm tra thư mục build."
	return {"error":issue,"folder":builder.FOLDER,"path":builder.DEST,"hash":hash}

func _unlock()->void:
	start.disabled=false
	fresh.disabled=false
	refresh.disabled=false
	browse.disabled=false

func _process(_dt:float)->void:
	if job==null or job.is_alive(): return
	var result=job.wait_to_finish()
	job=null
	_unlock()
	if not result is Dictionary or not result.has("error"):
		report.text="Tác vụ bị gián đoạn. Xem thông báo trong Output của Godot."
		return
	path_label.text=ProjectSettings.globalize_path(result.folder)
	path_label.tooltip_text=path_label.text
	if result.error!="":
		report.text="Chưa tạo được ZIP.\n\n"+str(result.error)
	else:
		start.disabled=true
		fresh.disabled=true
		start.text="Đã tạo ZIP"
		report.text="Đã ký và kiểm tra ZIP. Hãy giải nén vào thư mục mới để chơi thử.\n\n"+ProjectSettings.globalize_path(result.path)+"\n\nSHA-256   "+str(result.hash)+"\n\nGiữ riêng khóa ký tại "+OS.get_config_dir().path_join("CoTyPhu-Publisher/release.key")
	report.scroll_to_line(0)

func _exit_tree()->void:
	if job!=null: job.wait_to_finish()
