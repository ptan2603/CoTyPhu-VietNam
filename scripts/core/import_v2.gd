extends RefCounted
# Copy once, never move or update the source. Profile identity stays the same for room restores.
static func run() -> Error:
	var err:=_copy("saves_v26/","saves_v30/",true)
	if err!=OK: return err
	err=_copy("saves_v30/","saves_v31/",false)
	if err!=OK: return err
	err=_copy("saves_v31/","saves_v33/",false)
	if err!=OK: return err
	err=_copy("saves_v33/","saves_v34/",false)
	if err!=OK: return err
	err=_copy("saves_v34/","saves_v36/",false)
	if err!=OK: return err
	return _copy("saves_v36/","saves_v38/",false)

static func _copy(source:String,target:String,records:bool) -> Error:
	var root := "user://"+target
	var done := root+"import.done"
	if FileAccess.file_exists(done): return OK
	var jobs := {"offline_records_v1.json":"offline_records_v3.json","offline_records_v1.bak":"offline_records_v3.bak","pho_hoi_matches_v23.json":"pho_hoi_matches_v30.json","pho_hoi_matches_v23.json.bak":"pho_hoi_matches_v30.json.bak"}
	if not records: jobs.clear()
	if target=="saves_v34/":
		jobs={"pho_hoi_matches_v30.json":"pho_hoi_matches_v34.json","pho_hoi_matches_v30.json.bak":"pho_hoi_matches_v34.json.bak"}
	if target=="saves_v36/":
		jobs={"pho_hoi_matches_v34.json":"pho_hoi_matches_v36.json","pho_hoi_matches_v34.json.bak":"pho_hoi_matches_v36.json.bak"}
	if target=="saves_v38/":
		jobs={"pho_hoi_matches_v36.json":"pho_hoi_matches_v38.json","pho_hoi_matches_v36.json.bak":"pho_hoi_matches_v38.json.bak"}
	for group in ["offline/","online/"]:
		var old: String = source+group
		var dest: String = target+group
		var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"+dest))
		if err!=OK: return err
		var from_dir:=ProjectSettings.globalize_path("user://"+old)
		if not DirAccess.dir_exists_absolute(from_dir): continue
		for filename in DirAccess.get_files_at(from_dir):
			var key:=filename.get_basename()
			if (key=="legacy" or (key.length()==32 and key.is_valid_hex_number(false))) and filename.get_extension() in ["slot","bak","hidden"]:
				jobs[old+filename]=dest+filename
	for rel in jobs:
		var src:=ProjectSettings.globalize_path("user://"+str(rel))
		var to:=ProjectSettings.globalize_path("user://"+str(jobs[rel]))
		if not FileAccess.file_exists(src) or FileAccess.file_exists(to): continue
		var err:=DirAccess.copy_absolute(src,to+".part")
		if err!=OK: return err
		err=DirAccess.rename_absolute(to+".part",to)
		if err!=OK: return err
	var mark:=FileAccess.open(done,FileAccess.WRITE)
	if mark==null: return FileAccess.get_open_error()
	mark.store_8(1)
	return OK
