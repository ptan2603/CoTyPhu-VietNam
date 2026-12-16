extends Node

signal changed
signal failed(reason: String, retry_delay_ms: int)

const START_TIMEOUT_MS := 45000
const RATE_LIMIT_RETRY_MS := 30000
const POLL_MS := 250

var pid: int = -1
var address: String = ""
var status: String = ""
var deadline: int = 0
var next_poll: int = 0
var log_path: String = ""
var stopping: bool = false
var pattern := RegEx.new()
var rate_limit_pattern := RegEx.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pattern.compile("https://[a-z0-9-]+\\.trycloudflare\\.com")
	rate_limit_pattern.compile("(?i)(too many requests|rate[ -]limit(?:ed|ing)?|(?:http(?: status)?(?: code)?|status(?: code)?|response code|returned|error code)[\\s:=\\\"]+429\\b|\\b429\\s+(?:too many|error))")


func start(port: int = 8081) -> Error:
	var cleanup: Error = stop()
	if cleanup != OK:
		return cleanup
	if OS.get_name() != "Windows":
		status = "Tunnel tự động chỉ hỗ trợ Windows."
		changed.emit()
		return ERR_UNAVAILABLE
	var base: String = ProjectSettings.globalize_path("res://") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	var exe: String = base.path_join("tools/cloudflare/cloudflared.exe")
	if not FileAccess.file_exists(exe):
		status = "Thiếu tools/cloudflare/cloudflared.exe. Kiểm tra thư mục cạnh file game."
		changed.emit()
		return ERR_FILE_NOT_FOUND
	log_path = ProjectSettings.globalize_path("user://tunnel_%d_%d.log" % [OS.get_process_id(), Time.get_ticks_usec()])
	pid = OS.create_process(exe, PackedStringArray(["tunnel", "--url", "http://127.0.0.1:%d" % port, "--logfile", log_path, "--no-autoupdate"]), false)
	if pid <= 0:
		pid = -1
		status = "Không thể chạy Cloudflare. Kiểm tra file thực thi và quyền chạy."
		changed.emit()
		return ERR_CANT_FORK
	deadline = Time.get_ticks_msec() + START_TIMEOUT_MS
	status = "Đang khởi tạo Cloudflare…"
	changed.emit()
	return OK


func _process(_delta: float) -> void:
	if pid <= 0:
		return
	var now := Time.get_ticks_msec()
	if now < next_poll:
		return
	next_poll = now + POLL_MS
	var running := OS.is_process_running(pid)
	if stopping:
		if not running:
			_clear_process()
			changed.emit()
		return
	if running and not address.is_empty():
		return
	var details := FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	var rate_limited := address.is_empty() and rate_limit_pattern.search(details) != null
	if rate_limited:
		_fail("Cloudflare đang giới hạn tạo phòng (429). Hãy thử lại sau khi hết thời gian chờ.", RATE_LIMIT_RETRY_MS)
		return
	if not running:
		_fail("Cloudflare đã dừng. Kiểm tra mạng rồi thử lại.")
		return
	var found := pattern.search(details)
	if found != null and "Registered tunnel connection" in details:
		address = found.get_string().replace("https://", "wss://")
		status = "Tunnel đã đăng ký. Hãy gửi địa chỉ cho bạn bè."
		changed.emit()
	elif now >= deadline:
		_fail("Cloudflare không sẵn sàng sau 45 giây. Kiểm tra mạng rồi thử lại.")


func _fail(reason: String, retry_delay_ms: int = 0) -> void:
	var cleanup: Error = stop()
	status = reason if cleanup == OK else "%s %s" % [reason, status]
	changed.emit()
	failed.emit(status, retry_delay_ms)


func stop() -> Error:
	address = ""
	deadline = 0
	status = ""
	if pid > 0 and OS.is_process_running(pid):
		var result := OS.kill(pid)
		if result != OK and OS.is_process_running(pid):
			# Keep tracking the owned process; never launch a second one on cleanup failure.
			stopping = true
			status = "Chưa dừng được Cloudflare do game mở. Hãy thử lại."
			changed.emit()
			return result
	_clear_process()
	changed.emit()
	return OK


func _clear_process() -> void:
	pid = -1
	stopping = false
	next_poll = 0
	log_path = ""


func _exit_tree() -> void:
	stop()
