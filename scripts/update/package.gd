extends RefCounted
const REPO := "ptan2603/CoTyPhu-VietNam"
const API := "https://api.github.com/repos/"+REPO+"/releases/latest"
const SITE := "https://github.com/"+REPO+"/releases"
const PUBLIC := "update.pub"
const MANIFEST := "update.json"
const SIGNATURE := "update.sig"
const DIRECTORY := "PhienBan"
const LIMIT := 384*1024*1024
const REQUIRED := ["CoTyPhu.exe","CoTyPhu.pck","tools/cloudflare/cloudflared.exe","HUONG_DAN.txt","LUAT_CHOI.txt","CREDITS.txt","CHANGELOG.txt","update.pub"]

static func version_ok(v:String)->bool:
	var pieces:=v.split(".")
	if pieces.size()!=3: return false
	for item in pieces:
		if item.is_empty() or item.length()>6 or not item.is_valid_int() or int(item)<0 or str(int(item))!=item: return false
	return true

static func newer(a:String,b:String)->bool:
	if not version_ok(a) or not version_ok(b): return false
	for i in 3:
		var x:=int(a.get_slice(".",i))
		var y:=int(b.get_slice(".",i))
		if x!=y: return x>y
	return false

static func stem(v:String)->String:
	return "CoTyPhu_v"+v+"_Windows"

static func release(raw:Variant,local:String)->Dictionary:
	if not raw is Dictionary or raw.get("draft")!=false or raw.get("prerelease")!=false:
		return {"error":"Chưa có bản phát hành chính thức."}
	var tag:=str(raw.get("tag_name",""))
	var v:=tag.trim_prefix("v")
	if tag!="v"+v or not version_ok(v): return {"error":"Tag GitHub cần có dạng vX.Y.Z, ví dụ v4.8.0."}
	if not newer(v,local): return {"current":true}
	var file:=stem(v)+".zip"
	var url:=SITE+"/download/"+tag+"/"+file
	var item:Dictionary={}
	var assets=raw.get("assets")
	if assets is Array:
		for entry in assets:
			if entry is Dictionary and entry.get("name")==file and entry.get("state")=="uploaded" and entry.get("browser_download_url")==url:
				item=entry
	if item.is_empty(): return {"error":"Đã có v%s nhưng chưa có đúng gói Windows."%v}
	var digest:=str(item.get("digest","")).trim_prefix("sha256:")
	var bytes:=int(item.get("size",0)) if typeof(item.get("size")) in [TYPE_INT,TYPE_FLOAT] else 0
	if item.get("digest")!="sha256:"+digest or not valid_hash(digest) or bytes<=0 or bytes>LIMIT:
		return {"error":"Thiếu SHA-256 hoặc kích thước ZIP không hợp lệ. Đã dừng tải."}
	return {"version":v,"url":url,"bytes":bytes,"hash":digest,"notes":str(raw.get("body","")).replace("\r","").strip_edges().left(3000)}

static func valid_hash(h:String)->bool:
	return h.length()==64 and h.is_valid_hex_number(false) and h.to_lower()==h

static func safe_name(n:String)->bool:
	if REQUIRED.has(n): return true
	var re:=RegEx.new()
	re.compile("^(?:(?:x86_64|D3D12)/)?[a-zA-Z0-9_+-][a-zA-Z0-9_.+-]{0,94}\\.[dD][lL][lL]$")
	if not re.search(n) or n!="".join(n.split("\n")): return false
	var device:=n.get_file().get_slice(".",0).to_upper()
	return not device in ["CON","NUL","PRN","AUX"] and not (device.length()==4 and device.left(3) in ["COM","LPT"] and device.right(1).is_valid_int())

static func sha(data:PackedByteArray)->PackedByteArray:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	if ctx.update(data)!=OK: return PackedByteArray()
	return ctx.finish()

static func put(path:String,data:PackedByteArray)->bool:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	if not f: return false
	f.store_buffer(data)
	f.flush()
	var ok:=f.get_error()==OK and f.get_length()==data.size()
	f.close()
	return ok

static func small(path:String,limit:int=32768)->PackedByteArray:
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>limit: return PackedByteArray()
	return f.get_buffer(f.get_length())

static func manifest(data:PackedByteArray,sig:PackedByteArray,pub:PackedByteArray,v:String)->Dictionary:
	if data.is_empty() or data.size()>32768 or sig.size()!=384 or pub.is_empty() or not version_ok(v): return {}
	var key:=CryptoKey.new()
	if key.load_from_string(pub.get_string_from_utf8(),true)!=OK or not Crypto.new().verify(HashingContext.HASH_SHA256,sha(data),sig,key): return {}
	var info=JSON.parse_string(data.get_string_from_utf8())
	if not info is Dictionary or info.get("repo")!=REPO or info.get("version")!=v or info.get("schema")!=1 or info.get("platform")!="windows-x86_64": return {}
	var files=info.get("files")
	if not files is Dictionary or files.size()>48: return {}
	for name in REQUIRED:
		if not files.has(name): return {}
	var seen:={}
	for name in files:
		if not safe_name(name) or seen.has(name.to_lower()) or not valid_hash(str(files[name])): return {}
		seen[name.to_lower()]=true
	if files[PUBLIC]!=sha(pub).hex_encode(): return {}
	return files

static func trusted(root:String,folder:String,v:String)->bool:
	var base:=DirAccess.open(root)
	if not base or base.is_link(DIRECTORY): return false
	var pub:=small(root.path_join(PUBLIC),4096)
	var files:=manifest(small(folder.path_join(MANIFEST)),small(folder.path_join(SIGNATURE),512),pub,v)
	if files.is_empty(): return false
	var parent:=DirAccess.open(folder.get_base_dir())
	if not parent or parent.is_link(folder.get_file()): return false
	for sub in ["","D3D12","x86_64","tools","tools/cloudflare"]:
		var path:=folder.path_join(sub)
		if not DirAccess.dir_exists_absolute(path): continue
		var dir:=DirAccess.open(path)
		if not dir: return false
		for d in dir.get_directories():
			if dir.is_link(d) or sub.path_join(d) not in ["tools","tools/cloudflare","D3D12","x86_64"]: return false
		for n in dir.get_files():
			var rel:String=sub.path_join(n)
			if dir.is_link(n) or (not files.has(rel) and rel not in [MANIFEST,SIGNATURE]): return false
	for file in files:
		if FileAccess.get_sha256(folder.path_join(file))!=files[file]: return false
	return true

# Inspect the central directory before ZIPReader allocates decompressed buffers.
# Packages made by dong_goi are single-disk classic ZIPs, with no archive comment.
static func bounded(f:FileAccess)->bool:
	if f.get_length()<22: return false
	f.seek_end(-22)
	if f.get_32()!=0x06054b50 or f.get_32()!=0: return false
	var count:=f.get_16()
	if count<10 or count>56 or f.get_16()!=count: return false
	var length:=f.get_32()
	var offset:=f.get_32()
	if offset+length!=f.get_length()-22 or f.get_16()!=0: return false
	f.seek(offset)
	var total:=0
	for i in count:
		if f.get_position()+46>offset+length or f.get_32()!=0x02014b50: return false
		f.seek(f.get_position()+20)
		var unpacked:=f.get_32()
		var size:=f.get_16()
		var extra:=f.get_16()+f.get_16()
		if size<1 or size>260 or unpacked>LIMIT: return false
		f.seek(f.get_position()+12)
		var path:=f.get_buffer(size).get_string_from_utf8()
		if (unpacked==0)!=path.ends_with("/"): return false
		if path.get_file() in [MANIFEST,SIGNATURE,PUBLIC] and unpacked>32768: return false
		f.seek(f.get_position()+extra)
		total+=unpacked
	return total<=LIMIT*2 and f.get_position()==offset+length

static func stage(root:String,zip:String,meta:Dictionary)->String:
	var v:=str(meta.get("version",""))
	if not version_ok(v): return "Phiên bản không hợp lệ."
	var f:=FileAccess.open(zip,FileAccess.READ)
	if not f or f.get_length()!=meta.bytes or f.get_length()>LIMIT or FileAccess.get_sha256(zip)!=meta.hash: return "ZIP không khớp SHA-256 hoặc kích thước trên GitHub."
	if not bounded(f): return "Cấu trúc hoặc dung lượng giải nén không hợp lệ."
	f.close()
	var z:=ZIPReader.new()
	if z.open(zip)!=OK: return "Không đọc được gói Windows."
	var base:=stem(v)+"/"
	var list:=PackedStringArray()
	for name in z.get_files():
		if name in [base,base+"tools/",base+"tools/cloudflare/",base+"D3D12/",base+"x86_64/"]: continue
		list.append(name)
	if not list.has(base+MANIFEST) or not list.has(base+SIGNATURE): return "Bản này chưa được ký bằng công cụ đóng gói."
	var data:=z.read_file(base+MANIFEST)
	var sig:=z.read_file(base+SIGNATURE)
	var pub:=small(root.path_join(PUBLIC),4096)
	var files:=manifest(data,sig,pub,v)
	if files.is_empty(): return "Chữ ký không khớp khóa phát hành hoặc phiên bản. Đã dừng cài đặt."
	if list.size()!=files.size()+2: return "Gói chứa tệp ngoài danh sách đã ký."
	for n in files:
		if not list.has(base+n): return "Thiếu tệp "+n
	var parent:=root.path_join(DIRECTORY)
	var base_dir:=DirAccess.open(root)
	if not base_dir or base_dir.is_link(DIRECTORY): return "Thư mục cài đặt không hợp lệ."
	var destination:=parent.path_join(v)
	if DirAccess.dir_exists_absolute(destination):
		return "" if trusted(root,destination,v) else "Thư mục v%s đã tồn tại nhưng không còn nguyên vẹn. Hãy đổi tên thư mục này rồi thử lại."%v
	if DirAccess.make_dir_recursive_absolute(parent)!=OK: return "Không thể ghi vào thư mục game. Hãy giải nén game vào thư mục riêng."
	var temp:=parent.path_join("pending-"+Crypto.new().generate_random_bytes(12).hex_encode())
	if DirAccess.make_dir_absolute(temp)!=OK: return "Không tạo được thư mục tạm."
	var error:=""
	for n in list:
		var rel:=n.trim_prefix(base)
		var path:=temp.path_join(rel)
		var buf:=z.read_file(n)
		if files.has(rel) and sha(buf).hex_encode()!=files[rel]:
			error="Tệp sai nội dung đã ký • "+rel
			break
		if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK or not put(path,buf):
			error="Không ghi được bản cập nhật. Kiểm tra dung lượng và quyền ghi."
			break
	z.close()
	if error.is_empty() and not trusted(root,temp,v): error="Bản giải nén không qua kiểm tra."
	if error.is_empty() and DirAccess.rename_absolute(temp,destination)==OK: return ""
	for rel in files.keys()+[MANIFEST,SIGNATURE]: DirAccess.remove_absolute(temp.path_join(rel))
	for rel in ["tools/cloudflare","tools","D3D12","x86_64"]: DirAccess.remove_absolute(temp.path_join(rel))
	DirAccess.remove_absolute(temp)
	return "Không thể hoàn tất cài đặt." if error.is_empty() else error

static func folder(root:String,v:String)->String:
	return root.path_join(DIRECTORY).path_join(v)

static func active(root:String)->PackedStringArray:
	var text:=small(root.path_join(DIRECTORY+"/active.txt"),64).get_string_from_utf8()
	var parts:=text.split("\n")
	if parts.size()!=2 or not version_ok(parts[0]) or not version_ok(parts[1]): return []
	return parts

static func activate(root:String,v:String,previous:String)->bool:
	if not version_ok(v) or not version_ok(previous): return false
	var dir:=DirAccess.open(root)
	if not dir or dir.is_link(DIRECTORY): return false
	var path:=root.path_join(DIRECTORY+"/active.txt")
	var tmp:=path+"."+Crypto.new().generate_random_bytes(12).hex_encode()
	if put(tmp,(v+"\n"+previous).to_utf8_buffer()) and DirAccess.rename_absolute(tmp,path)==OK: return true
	DirAccess.remove_absolute(tmp)
	return false
