extends Node

const Settings = preload("res://scripts/ui/game_settings.gd")
const ROOT = "res://assets/audio/"
const FADE_TIME = 0.6
# Keep frequent clicks/steps quieter than gameplay cues, independent of the SFX slider.
const EVENTS := ["ph_tet", "ph_boom", "ph_crisis", "ph_rain", "ph_works", "ph_market", "ph_start", "ph_double",
	"festival", "power_outage", "shield", "river_storm", "quake", "shield_block",
	"grid_repair", "district", "lanterns_out", "debt_warning", "victory", "match_loss", "bankruptcy", "jail"]
const CUE_GAIN_DB := {"river_storm": -2.0, "quake": -3.0, "district": -2.0, "ui_click": -11.0, "token_move": -10.0, "money_gain": -3.0, "money_loss": -2.0, "turn_change": -2.0}
const CUE_GAP_MS := {"ph_purchase":180, "ph_upgrade":180, "ph_start":200, "ui_click": 100, "token_move": 85, "money_gain": 120, "money_loss": 120, "turn_change": 120}
var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var streams: Dictionary = {}
var current_music: String = ""
var requested_music: String = ""
var transition: Tween
var web_unlocked: bool = false
var next_voice: int = 0
var active_voices: Dictionary = {}
var last_cue_ms: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Settings.apply(Settings.load_values())
	get_tree().root.size_changed.connect(Settings.update_render_quality)
	music_player = AudioStreamPlayer.new()
	music_player.bus = &"Music"
	add_child(music_player)
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		sfx_players.append(voice)
	web_unlocked = not OS.has_feature("web")
	get_tree().node_added.connect(_watch_button)

func _watch_button(node: Node) -> void:
	if node is BaseButton:
		var callback := play_sfx.bind("ui_click")
		if not node.pressed.is_connected(callback):
			node.pressed.connect(callback)

func _input(event: InputEvent) -> void:
	if not web_unlocked and event.is_pressed() and (event is InputEventMouseButton or event is InputEventKey or event is InputEventScreenTouch):
		web_unlocked = true
		play_music(requested_music)

func _stream(path: String) -> AudioStream:
	if not streams.has(path):
		if not ResourceLoader.exists(path):
			push_warning("Audio missing: " + path)
			return null
		streams[path] = load(path)
	return streams[path] as AudioStream

func play_music(key: String) -> void:
	if key not in ["menu", "gameplay"]:
		return
	requested_music = key
	if not web_unlocked:
		return
	if current_music == key and music_player.playing:
		if transition != null and transition.is_valid():
			transition.kill()
		transition = create_tween()
		transition.tween_property(music_player, "volume_db", 0.0, FADE_TIME)
		return
	var stream := _stream(ROOT + "music/" + key + "_music.ogg") as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	if transition != null and transition.is_valid():
		transition.kill()
	transition = create_tween()
	if music_player.playing:
		transition.tween_property(music_player, "volume_db", -40.0, FADE_TIME)
	transition.tween_callback(_start_music.bind(key, stream))
	transition.tween_property(music_player, "volume_db", 0.0, FADE_TIME)

func _start_music(key: String, stream: AudioStream) -> void:
	music_player.stop()
	music_player.stream = stream
	music_player.volume_db = -40.0
	current_music = key
	music_player.play()

func stop_music() -> void:
	get_tree().call_group("map_audio","fade_out")
	requested_music = ""
	current_music = ""
	if transition != null and transition.is_valid():
		transition.kill()
	transition = create_tween()
	transition.tween_property(music_player, "volume_db", -40.0, FADE_TIME)
	transition.tween_callback(music_player.stop)

func play_sfx(key: String) -> void:
	if not web_unlocked:
		return
	if key == "purchase":
		key = "building"
	var now := Time.get_ticks_msec()
	var gap: int = CUE_GAP_MS.get(key, 0)
	if last_cue_ms.has(key) and now - int(last_cue_ms[key]) < gap:
		return
	var stream := _stream(ROOT + "sfx/" + key + ".wav")
	if stream == null:
		return
	var previous: AudioStreamPlayer = active_voices.get(key) as AudioStreamPlayer
	if is_instance_valid(previous) and previous.stream == stream:
		previous.stop()
	var voice: AudioStreamPlayer = sfx_players[next_voice]
	for candidate in sfx_players:
		if not candidate.playing:
			voice = candidate
			break
	next_voice = (sfx_players.find(voice) + 1) % sfx_players.size()
	voice.stop()
	voice.bus = &"Events" if key in EVENTS else &"SFX"
	voice.stream = stream
	voice.volume_db = CUE_GAIN_DB.get(key, 0.0)
	active_voices[key] = voice
	last_cue_ms[key] = now
	voice.play()


func stop_cue(key: String) -> void:
	var voice := active_voices.get(key) as AudioStreamPlayer
	if is_instance_valid(voice) and voice.stream == streams.get(ROOT + "sfx/" + key + ".wav"):
		voice.stop()
	active_voices.erase(key)

func stop_all_sfx() -> void:
	for voice in sfx_players:
		if is_instance_valid(voice):
			voice.stop()
	active_voices.clear()
	last_cue_ms.clear()

func duck_music() -> void:
	if not is_instance_valid(music_player):
		return
	if transition != null and transition.is_valid():
		transition.kill()
	transition = create_tween()
	transition.tween_property(music_player, "volume_db", -12.0, 0.4)
