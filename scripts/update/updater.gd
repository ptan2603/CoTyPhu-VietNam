extends Node
const P=preload("res://scripts/update/package.gd")
const Screen=preload("res://scripts/ui/update_panel.gd")
const FLAG:="--ctp-start="
var local:=str(ProjectSettings.get_setting("application/config/version"))
var root_dir:=""
var menu:Control
var button:Button
var screen:Screen
var state:="idle"
var detail:=""
var meta:Dictionary={}
var request:HTTPRequest
var task:Thread
var temp:=""
var target:=""
var fallback:=""
var ticket:=""
var pid:=-1
var deadline:=0
var starting:=false
var installed:=false

func setup(host:Control,entry:Button)->void:
	set_process(false)
	menu=host
	button=entry
	_label()
	if not OS.has_feature("windows") or OS.has_feature("editor") or DisplayServer.get_name()=="headless":
		_render_state("manual")
		return
	var here:=OS.get_executable_path().replace("\\","/").get_base_dir()
	installed=here.get_base_dir().get_file()==P.DIRECTORY and here.get_file()==local
	root_dir=here.get_base_dir().get_base_dir() if installed else here
	if get_tree().has_meta("ctp_update_checked"): return
	get_tree().set_meta("ctp_update_checked",true)
	if installed:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with(FLAG):
				var token:=arg.trim_prefix(FLAG)
				if token.length()==32 and token.is_valid_hex_number(false):
					_child("user://ctp-"+token)
					return
	if P.small(root_dir.path_join(P.PUBLIC),4096).is_empty():
		_render_state("manual")
		return
	var selected:=P.active(root_dir)
	if not installed and selected.size()==2 and P.newer(selected[0],local):
		starting=true
		fallback=selected[1]
		_boot(selected[0])
		return
	check()

func _label()->void:
	button.text="v"+local+"    ·    "+("Có bản mới" if state in ["found","ready"] else "Cập nhật")
	button.add_theme_color_override("font_color",Screen.GOLD if state in ["found","ready"] else Screen.MINT)

func open()->void:
	if not is_instance_valid(screen):
		screen=Screen.new()
		menu.menu_scroll.hide()
		menu.add_child(screen)
		screen.chosen.connect(_choose)
	screen.render(state,meta,detail)
	if state=="idle": check()

func _render_state(mode:String,why:String="")->void:
	state=mode
	set_process(mode in ["loading","verify","boot"])
	detail=why
	_label()
	if is_instance_valid(screen): screen.render(state,meta,detail)

func _choose(cmd:String)->void:
	if cmd=="close":
		if state in ["loading","verify","boot"]: return
		screen.queue_free()
		screen=null
		menu.menu_scroll.show()
		button.grab_focus()
	elif cmd==state:
		match cmd:
			"manual": OS.shell_open(P.SITE+"/latest")
			"found": _download()
			"loading":
				_cancel()
				_render_state("found","Đã hủy tải. Khi cần bạn có thể tải lại từ đầu.")
			"ready": _boot(meta.version)
			"idle","current","back","error": check()

func check()->void:
	meta={}
	_render_state("checking")
	_fetch(false)

func _download()->void:
	temp="user://ctp-"+Crypto.new().generate_random_bytes(16).hex_encode()+".part"
	_render_state("loading")
	_fetch(true)

func _fetch(binary:bool)->void:
	var req:=HTTPRequest.new()
	request=req
	req.use_threads=true
	req.accept_gzip=false
	req.max_redirects=4 if binary else 0
	req.timeout=360 if binary else 15
	req.body_size_limit=meta.bytes if binary else 1048576
	if binary: req.download_file=temp
	add_child(req)
	req.request_completed.connect(_response.bind(req,binary),CONNECT_ONE_SHOT)
	var headers:=PackedStringArray(["User-Agent: CoTyPhu-VietNam/"+local,"Accept: "+("application/octet-stream" if binary else "application/vnd.github+json")])
	if req.request(meta.url if binary else P.API,headers)!=OK:
		_cancel()
		_render_state("error","Không thể bắt đầu kết nối. Hãy kiểm tra mạng và quyền ghi tệp.")

func _response(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray,req:HTTPRequest,binary:bool)->void:
	if req!=request: return
	request=null
	req.queue_free()
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		_clean()
		_render_state("error","GitHub giới hạn lượt kiểm tra. Hãy thử lại sau." if code in [403,429] else "")
		return
	if binary:
		_render_state("verify")
		_run(P.stage.bind(root_dir,temp,meta.duplicate()))
		return
	var data:=P.release(JSON.parse_string(body.get_string_from_utf8()),local)
	if data.has("error"): _render_state("error",data.error)
	elif data.has("current"): _render_state("current")
	else:
		meta=data
		_render_state("found")

func _clean()->void:
	if temp!="":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		temp=""

func _cancel()->void:
	if is_instance_valid(request):
		var old:=request
		request=null
		old.cancel_request()
		old.queue_free()
	_clean()

func _run(job:Callable)->void:
	task=Thread.new()
	if task.start(job)!=OK:
		task=null
		_clean()
		if state=="boot": _failed()
		else: _render_state("error","Không thể bắt đầu kiểm tra. Hãy mở lại game.")

func _boot(v:String)->void:
	target=v
	_render_state("boot")
	open()
	_run(P.trusted.bind(root_dir,P.folder(root_dir,v),v))

func _launch()->void:
	var audio:=get_node("/root/AudioManager")
	audio.stop_music()
	audio.stop_all_sfx()
	var token:=Crypto.new().generate_random_bytes(16).hex_encode()
	ticket="user://ctp-"+token
	pid=OS.create_process(P.folder(root_dir,target).path_join("CoTyPhu.exe"),["--",FLAG+token])
	deadline=Time.get_ticks_msec()+45000
	if pid<=0: _failed()

func _child(path:String)->void:
	_render_state("boot")
	open()
	await get_tree().process_frame
	await get_tree().process_frame
	if not P.put(path+".ready",local.to_utf8_buffer()):
		get_tree().quit(1)
		return
	var until:=Time.get_ticks_msec()+50000
	while Time.get_ticks_msec()<until:
		if FileAccess.file_exists(path+".ok") and P.small(path+".ok",64).get_string_from_utf8()==local:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".ok"))
			_render_state("idle")
			_choose("close")
			check()
			return
		await get_tree().create_timer(0.12).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".ready"))
	get_tree().quit(1)

func _failed()->void:
	get_node("/root/AudioManager").play_music("menu")
	pid=-1
	if ticket!="": DirAccess.remove_absolute(ProjectSettings.globalize_path(ticket+".ready"))
	ticket=""
	if starting:
		if P.newer(fallback,local) and P.newer(target,fallback):
			var prior:=fallback
			fallback=local
			P.activate(root_dir,prior,local)
			_boot(prior)
			return
		P.activate(root_dir,local,local)
	starting=false
	meta={}
	_render_state("back")

func _process(_delta:float)->void:
	if task!=null and not task.is_alive():
		var result=task.wait_to_finish()
		task=null
		_clean()
		if state=="verify":
			if result is String and result=="": _render_state("ready")
			else: _render_state("error",str(result) if result is String else "Không đọc được ZIP.")
		elif state=="boot":
			if result==true: _launch()
			else: _failed()
	if state=="loading" and is_instance_valid(request) and is_instance_valid(screen):
		screen.set_progress(request.get_downloaded_bytes(),meta.bytes)
	if pid<=0: return
	if Time.get_ticks_msec()>deadline or not OS.is_process_running(pid):
		_failed()
		return
	if FileAccess.file_exists(ticket+".ready") and P.small(ticket+".ready",64).get_string_from_utf8()==target:
		if not starting and not P.activate(root_dir,target,local):
			_failed()
			return
		if not P.put(ticket+".ok",target.to_utf8_buffer()):
			if not starting: P.activate(root_dir,local,local)
			_failed()
			return
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ticket+".ready"))
		pid=-1
		get_tree().quit()

func _exit_tree()->void:
	if task!=null: task.wait_to_finish()
	_cancel()
