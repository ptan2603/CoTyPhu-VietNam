extends RefCounted

const PATH = "user://settings.cfg"
const DEFAULTS = {"master": 100, "music": 80, "sfx": 80, "resolution": 1, "fullscreen": false, "vsync": true, "rotation": 60, "zoom": 1.0, "fps_limit": 0, "show_fps": false}
const FPS_LIMITS = [0, 30, 60, 120]
const SIZES = [Vector2i(1024, 600), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]

static func load_values() -> Dictionary:
	var values := DEFAULTS.duplicate()
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in DEFAULTS:
			var value: Variant = config.get_value("settings", key, DEFAULTS[key])
			if typeof(value) == typeof(DEFAULTS[key]):
				values[key] = value
	for key in ["master", "music", "sfx"]:
		values[key] = clampi(int(values[key]), 0, 100)
	values["resolution"] = clampi(int(values["resolution"]), 0, SIZES.size() - 1)
	values["rotation"] = clampi(int(values["rotation"]), 20, 180)
	values["zoom"] = clampf(float(values["zoom"]), 0.25, 3.0)
	values["fps_limit"] = clampi(int(values["fps_limit"]), 0, FPS_LIMITS.size() - 1)
	return values

static func save_values(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	for key in DEFAULTS:
		config.set_value("settings", key, values[key])
	return config.save(PATH)

static func apply_audio(values: Dictionary) -> void:
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for key in ["master", "music", "sfx"]:
		var bus: int = AudioServer.get_bus_index({"master": "Master", "music": "Music", "sfx": "SFX"}[key])
		var volume: float = float(values[key]) / 100.0
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))

static func apply(values: Dictionary) -> void:
	apply_audio(values)
	Engine.max_fps = FPS_LIMITS[int(values.get("fps_limit", 0))]
	Engine.set_meta("ctp_show_fps", bool(values.get("show_fps", false)))
	if not OS.has_feature("web"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
		if not values["fullscreen"]:
			var requested: Vector2i = SIZES[int(values["resolution"])]
			var available: Vector2i = DisplayServer.screen_get_usable_rect().size
			DisplayServer.window_set_size(Vector2i(mini(requested.x, available.x), mini(requested.y, available.y)))
