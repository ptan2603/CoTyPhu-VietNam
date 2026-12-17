extends SceneTree
# Run from the project root after a Windows release export. Never starts the game or tunnel.
const VERSION := "2.5.0"
const FOLDER := "res://build/windows_v" + VERSION + "/"
const NAME := "CoTyPhu_v" + VERSION + "_Windows"
const DEST := "res://build/" + NAME + ".zip"
const TUNNEL := "tools/cloudflare/cloudflared.exe"

func _initialize() -> void:
	var status := _package()
	if not status.is_empty():
		printerr(status)
		quit(1)
	else:
		print(ProjectSettings.globalize_path(DEST))
		print("SHA-256  ", FileAccess.get_sha256(DEST))
		quit(0)

func _package() -> String:
	if not OS.has_feature("editor") or ProjectSettings.get_setting("application/config/version") != VERSION:
		return "Hãy dùng Godot Editor tại thư mục dự án v" + VERSION
	if FileAccess.file_exists(DEST) or FileAccess.file_exists(DEST + ".tmp"):
		return "Đã có tệp ZIP hoặc tệp tạm trong build. Hãy đổi tên hoặc di chuyển tệp cũ."
	var files := {"CoTyPhu.exe": FOLDER + "CoTyPhu.exe", "CoTyPhu.pck": FOLDER + "CoTyPhu.pck"}
	files[TUNNEL] = "res://" + TUNNEL
	for doc in ["HUONG_DAN.txt", "LUAT_CHOI.txt", "CREDITS.txt", "CHANGELOG.txt"]:
		files[doc] = "res://release_docs/" + doc
	for path in files.values():
		var source := FileAccess.open(path, FileAccess.READ)
		if source == null or source.get_length() <= 0:
			return "Thiếu tệp hoặc tệp trống — " + str(path)
	for sub in ["", "x86_64/", "D3D12/"]:
		if not DirAccess.dir_exists_absolute(FOLDER + sub):
			continue
		for file in DirAccess.get_files_at(FOLDER + sub):
			if file.get_extension().to_lower() == "dll":
				files[sub + file] = FOLDER + sub + file
	var temp := ProjectSettings.globalize_path(DEST + ".tmp")
	var archive := ZIPPacker.new()
	if archive.open(temp) != OK:
		return "Không tạo được ZIP. Hãy kiểm tra quyền ghi vào build."
	for entry in files:
		var data := FileAccess.get_file_as_bytes(files[entry])
		if data.is_empty() or archive.start_file(NAME + "/" + entry) != OK or archive.write_file(data) != OK or archive.close_file() != OK:
			archive.close()
			DirAccess.remove_absolute(temp)
			return "Không ghi được " + str(entry)
	if archive.close() != OK or not _verify(temp, files):
		DirAccess.remove_absolute(temp)
		return "Kiểm tra ZIP thất bại. Hãy kiểm tra dung lượng trống."
	if DirAccess.rename_absolute(temp, ProjectSettings.globalize_path(DEST)) != OK:
		return "Không đổi được tên ZIP trong build. Hãy kiểm tra tệp .tmp."
	return ""

func _verify(path: String, files: Dictionary) -> bool:
	var archive := ZIPReader.new()
	if archive.open(path) != OK:
		return false
	var count := 0
	for name_in_zip in archive.get_files():
		if not name_in_zip.ends_with("/"):
			count += 1
	var good := count == files.size()
	for entry in files:
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		var bytes := archive.read_file(NAME + "/" + entry)
		if bytes.is_empty() or digest.update(bytes) != OK or digest.finish().hex_encode() != FileAccess.get_sha256(files[entry]):
			good = false
			break
	archive.close()
	return good
