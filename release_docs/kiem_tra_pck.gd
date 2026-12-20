extends SceneTree
# Called by the local publisher on a Godot export it has just built.
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or ProjectSettings.get_setting("application/config/name","")!=args[0] or ProjectSettings.get_setting("application/config/version","")!=args[1]:
		printerr("CHECK_VERSION_MISMATCH")
		quit(2)
		return
	if not ResourceLoader.exists("res://scripts/update/updater.gd"):
		quit(3)
		return
	print("CTP_VERSION_OK "+args[1])
	quit(0)
