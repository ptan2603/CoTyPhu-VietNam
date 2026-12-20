extends SceneTree
# Same packager for the headless CLI and the F6 publishing panel.
func _initialize() -> void:
	var builder := Builder.new()
	var status := builder.package()
	if not status.is_empty():
		printerr(status)
		quit(1)
	else:
		print(ProjectSettings.globalize_path(builder.DEST))
		print("SHA-256  ", FileAccess.get_sha256(builder.DEST))
		quit(0)

class Builder extends RefCounted:
	const P = preload("res://scripts/update/package.gd")
	var VERSION := str(ProjectSettings.get_setting("application/config/version"))
	var FOLDER := "res://build/windows/"
	var NAME := "CoTyPhu_v" + VERSION + "_Windows"
	var DEST := "res://build/" + NAME + ".zip"
	const TUNNEL := "tools/cloudflare/cloudflared.exe"

	func missing_export() -> PackedStringArray:
		var missing := PackedStringArray()
		for name in ["CoTyPhu.exe", "CoTyPhu.pck"]:
			var f := FileAccess.open(FOLDER + name, FileAccess.READ)
			if f == null or f.get_length() == 0: missing.append(name)
		return missing

	func preflight() -> String:
		if not OS.has_feature("editor") or not P.version_ok(VERSION):
			return "Hãy dùng Godot Editor tại thư mục dự án v" + VERSION
		var signing_key:=OS.get_config_dir().path_join("CoTyPhu-Publisher/release.key")
		if not FileAccess.file_exists(signing_key):
			return "Hãy khôi phục khóa đã dùng để ký v4.7.0 tại "+signing_key
		if FileAccess.file_exists(DEST) or FileAccess.file_exists(DEST + ".tmp"):
			return "Đã có tệp ZIP hoặc tệp tạm trong build. Hãy đổi tên hoặc di chuyển tệp cũ."
		var helper := FileAccess.open("res://" + TUNNEL, FileAccess.READ)
		if helper == null or helper.get_length() == 0:
			return "Thiếu công cụ tạo phòng Online. Chép cloudflared.exe từ bản game đang dùng vào thư mục dự án, đúng vị trí sau.\n\n" + ProjectSettings.globalize_path("res://" + TUNNEL)
		return ""

	func package() -> String:
		var issue := preflight()
		if issue != "": return issue
		var missing := missing_export()
		if not missing.is_empty():
			return "Thiếu hoặc không đọc được " + ", ".join(missing) + " trong " + ProjectSettings.globalize_path(FOLDER) + "\nChạy DONG_GOI_48.tscn bằng F6 để xuất Windows và ký."
		# Inspect the local export in a separate process before signing its manifest.
		var lines := []
		var code := OS.execute(OS.get_executable_path(), [
			"--headless", "--main-pack", ProjectSettings.globalize_path(FOLDER+"CoTyPhu.pck"),
			"--script", ProjectSettings.globalize_path("res://release_docs/kiem_tra_pck.gd"),
			"--", str(ProjectSettings.get_setting("application/config/name")), VERSION
		], lines, true)
		if code!=0 or not ("\n".join(lines)).contains("CTP_VERSION_OK "+VERSION):
			return "PCK sai phiên bản hoặc không đọc được. Hãy xuất lại Windows Desktop v"+VERSION+" rồi ký lại."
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
		var err := _sign(files)
		if err != "": return err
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
		return good and P.bounded(FileAccess.open(path,FileAccess.READ))

	func _sign(files:Dictionary)->String:
		var dir:=OS.get_config_dir().path_join("CoTyPhu-Publisher")
		var path:=dir.path_join("release.key")
		var key:=CryptoKey.new()
		if key.load(path)!=OK or key.is_public_only(): return "Không đọc được khóa ký tại "+path
		var pub:=key.save_to_string(true).to_utf8_buffer()
		# Fresh exports use a separate directory. Also check the previous public key if available.
		for reference in [FOLDER+P.PUBLIC, "res://build/windows/"+P.PUBLIC]:
			if FileAccess.file_exists(reference) and P.small(reference,4096)!=pub:
				return "Khóa ký khác với khóa công khai tại "+reference+". Hãy kiểm tra khóa phát hành gốc."
		if not P.put(FOLDER+P.PUBLIC,pub): return "Không ghi được khóa công khai."
		files[P.PUBLIC]=FOLDER+P.PUBLIC
		var hashes:={}
		for n in files:
			hashes[n]=FileAccess.get_sha256(files[n])
		var data:=JSON.stringify({"schema":1,"platform":"windows-x86_64","repo":P.REPO,"version":VERSION,"files":hashes}).to_utf8_buffer()
		var sig:=Crypto.new().sign(HashingContext.HASH_SHA256,P.sha(data),key)
		if P.manifest(data,sig,pub,VERSION).is_empty(): return "Kiểm tra chữ ký, tên tệp hoặc khóa thất bại."
		if not P.put(FOLDER+P.MANIFEST,data) or not P.put(FOLDER+P.SIGNATURE,sig): return "Không ghi được chữ ký."
		files[P.MANIFEST]=FOLDER+P.MANIFEST
		files[P.SIGNATURE]=FOLDER+P.SIGNATURE
		return ""

	func export_release(editor:String, project:String) -> String:
		var problem := preflight()
		if problem != "": return problem
		if DirAccess.make_dir_recursive_absolute("res://build") != OK:
			return "Không tạo được thư mục build. Hãy kiểm tra quyền ghi trong dự án."
		var normal := FOLDER.trim_suffix("/")
		var temp := normal + "_auto_" + Crypto.new().generate_random_bytes(6).hex_encode()
		if DirAccess.make_dir_absolute(temp) != OK:
			return "Không tạo được thư mục riêng cho bản Windows mới."
		var output := PackedStringArray(["--headless", "--path", project, "--export-release", "Windows Desktop", ProjectSettings.globalize_path(temp + "/CoTyPhu.exe")])
		var lines := []
		var code := OS.execute(editor, output, lines, true)
		var text := "\n".join(lines).to_lower()
		var original := FOLDER
		FOLDER = temp + "/"
		var missing := missing_export()
		if code != 0 or not missing.is_empty():
			FOLDER = original
			DirAccess.remove_absolute(temp)
			if "no export template" in text or "windows_release_x86_64.exe" in text or "missing export template" in text:
				return "Thiếu bộ xuất Windows cho Godot " + str(Engine.get_version_info().string).get_slice(".stable",0) + ".\n\nNhấn F8. Vào Editor → Manage Export Templates, chọn Download and Install. Sau khi cài xong, mở lại cảnh này và nhấn F6."
			if code == 0 and missing.has("CoTyPhu.pck"):
				return "Chưa xuất được CoTyPhu.pck riêng. Vào Project → Export → Windows Desktop và bỏ chọn Embed PCK rồi thử lại."
			return "Xuất Windows thất bại (mã %d).\n\nVào Project → Export → Windows Desktop, kiểm tra cảnh báo và thử Export Project. Lưu CoTyPhu.exe tại\n%s" % [code,ProjectSettings.globalize_path(original)]
		# Only adopt the default location when there is no prior export.
		if DirAccess.dir_exists_absolute(normal):
			# Leave partial or differently named manual exports untouched.
			var dir := DirAccess.open(normal)
			if dir and dir.get_files().is_empty() and dir.get_directories().is_empty():
				DirAccess.remove_absolute(normal) # only succeeds if still empty
		if not DirAccess.dir_exists_absolute(normal) and DirAccess.rename_absolute(temp,normal)==OK:
			FOLDER = original
		return ""
