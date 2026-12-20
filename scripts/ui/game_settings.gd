extends RefCounted

const PATH = "user://settings.cfg"
const DEFAULTS = {"master": 100, "music": 80, "ambience": 48, "sfx": 80, "events": 80, "follow_camera": true, "night_fx": true, "resolution": 3, "fullscreen": false, "vsync": true, "rotation": 60, "zoom": 1.0, "fps_limit": 0, "show_fps": false, "sharp_render": true, "map_brightness": 100, "render_quality": 100, "msaa": 1, "dice_mode": 0, "social_mode": 0, "social_text": true}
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
		if not config.has_section_key("settings", "events"):
			values["events"] = values["sfx"]
		if not config.has_section_key("settings", "ambience"):
			values["ambience"] = mini(DEFAULTS.ambience,values.music)
	for key in ["master", "music", "sfx", "events", "ambience"]:
		values[key] = clampi(int(values[key]), 0, 100)
	values["resolution"] = clampi(int(values["resolution"]), 0, SIZES.size() - 1)
	values["rotation"] = clampi(int(values["rotation"]), 20, 180)
	values["zoom"] = clampf(float(values["zoom"]), 0.25, 3.0)
	values["fps_limit"] = clampi(int(values["fps_limit"]), 0, FPS_LIMITS.size() - 1)
	values["map_brightness"] = clampi(int(values["map_brightness"]), 50, 150)
	values["render_quality"] = clampi(int(values["render_quality"]), 75, 200)
	values["msaa"] = clampi(int(values["msaa"]), 0, 3)
	values["dice_mode"] = clampi(int(values["dice_mode"]),0,2)
	values["social_mode"] = clampi(int(values["social_mode"]),0,2)
	return values

static func save_values(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	for key in DEFAULTS:
		config.set_value("settings", key, values.get(key, DEFAULTS[key]))
	return config.save(PATH)

static func apply_audio(values: Dictionary) -> void:
	for bus in ["Music", "SFX", "Events", "Ambience"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for key in ["master", "music", "sfx", "events", "ambience"]:
		var bus: int = AudioServer.get_bus_index({"master": "Master", "music": "Music", "sfx": "SFX", "events": "Events", "ambience": "Ambience"}[key])
		var volume: float = float(values.get(key, values["sfx"])) / 100.0
		AudioServer.set_bus_mute(bus, volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))

static func apply(values: Dictionary, apply_display: bool = true) -> void:
	apply_audio(values)
	Engine.max_fps = FPS_LIMITS[int(values.get("fps_limit", 0))]
	Engine.set_meta("ctp_show_fps", bool(values.get("show_fps", false)))
	Engine.set_meta("ctp_sharp_render", bool(values.get("sharp_render", true)))
	if apply_display and not OS.has_feature("web"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if values["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
		if not values["fullscreen"]:
			var requested: Vector2i = SIZES[int(values["resolution"])]
			var available: Vector2i = DisplayServer.screen_get_usable_rect().size
			DisplayServer.window_set_size(Vector2i(mini(requested.x, available.x), mini(requested.y, available.y)))

	apply_graphics(values)

static func update_render_quality() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var window: Window = tree.root
	var scale_value: float = float(Engine.get_meta("ctp_render_quality", 100)) / 100.0
	if not OS.has_feature("web") and bool(Engine.get_meta("ctp_sharp_render", true)):
		# Supersample small windows, but cap GPU cost. UI stays at native resolution.
		var height: float = maxf(1.0, minf(float(window.size.y), float(window.size.x) * 9.0 / 16.0))
		scale_value = maxf(scale_value, clampf(900.0 / height, 1.0, 1.5))
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	window.scaling_3d_scale = scale_value

static func apply_graphics(values: Dictionary) -> void:
	Engine.set_meta("ctp_social_mode",clampi(int(values.get("social_mode",0)),0,2))
	Engine.set_meta("ctp_social_text",bool(values.get("social_text",true)))
	Engine.set_meta("ctp_dice_mode",clampi(int(values.get("dice_mode",0)),0,2))
	Engine.set_meta("ctp_night_fx", bool(values.get("night_fx", true)))
	Engine.set_meta("ctp_map_brightness", int(values.get("map_brightness", 100)))
	Engine.set_meta("ctp_render_quality", int(values.get("render_quality", 100)))
	Engine.set_meta("ctp_sharp_render", bool(values.get("sharp_render", true)))
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	tree.root.msaa_3d = int(values.get("msaa", 1)) as Viewport.MSAA
	update_render_quality()
	tree.call_group("ctp_map_graphics", "apply_map_brightness")
	tree.call_group("ctp_ambient", "apply_detail")
