extends AudioStreamPlayer
# Owned by the match (or audition scene), never by a network peer.
const NOTES := ["Chuông gió bên sông","Phố xe và chuông xe đạp","Chim hót và chuông xa","Sóng vỗ bờ biển","Mái chèo và nước vỗ"]
var place := -1
var muted := false
var fade: Tween

func select(index: int) -> void:
	if index==place and playing: return
	if index<0 or index>=NOTES.size(): return
	place = index
	bus = &"Ambience"
	if is_instance_valid(fade): fade.kill()
	fade = create_tween()
	if playing:
		fade.tween_property(self,"volume_db",-45.0,0.18)
	fade.tween_callback(_start.bind(index))
	fade.tween_property(self,"volume_db",-2.0,0.68)

func _start(index: int) -> void:
	var track := load("res://assets/audio/places/place_%d.ogg"%index) as AudioStreamOggVorbis
	if track==null: return
	track.loop = true
	stream = track
	volume_db = -45.0
	play()
	stream_paused = muted

func fade_out() -> void:
	place = -1
	if is_instance_valid(fade): fade.kill()
	fade = create_tween()
	fade.tween_property(self,"volume_db",-50.0,0.45)
	fade.tween_callback(stop)

func _ready() -> void:
	add_to_group("map_audio")

func _exit_tree() -> void:
	if is_instance_valid(fade): fade.kill()
	stop()
	stream = null
