class_name PlayerToken
extends Node3D

const Actor = preload("res://scripts/pho_hoi/actor.gd")
const Visuals = preload("res://scripts/board/board_visuals.gd")
@onready var body: Node3D = $Body
@onready var number_label: Label3D = $NumberLabel

var player_data: PlayerData
var actor := Actor.new()
var active_ring: MeshInstance3D
# Sizes here only affect the board, not the character picker.
const SOLO_SIZE := 0.257
const PAIR_SIZE := 0.243
const GROUP_SIZE := 0.236
const JAIL_SIZE := 0.234
const CAMERA_YAW := -PI / 4.0
var face_target := CAMERA_YAW
var travelling := false
var label_height := 0.87
var active := false

func setup(data: PlayerData) -> void:
	player_data = data
	Visuals.cylinder(body, 0.188, 0.20, 0.046, Vector3(0, 0.026, 0), data.player_color, 32)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.19
	ring.outer_radius = 0.239
	active_ring = Visuals.mesh_part(self, ring, Vector3(0, 0.035, 0), Color("#FFF3A0"))
	active_ring.hide()
	body.add_child(actor)
	actor.scale = Vector3.ONE * SOLO_SIZE
	actor.position.y = 0.05
	actor.rotation.y = CAMERA_YAW
	actor.setup(data.character_id, data.player_color, true)
	number_label.text = str(data.player_id + 1)
	number_label.position.y = label_height
	number_label.pixel_size = 0.0034
	number_label.outline_modulate = Color("#101923")

func fit_group(count: int, in_jail_tile: bool = false) -> void:
	var factor := SOLO_SIZE if count <= 1 else (PAIR_SIZE if count == 2 else GROUP_SIZE)
	if in_jail_tile:
		factor = JAIL_SIZE
	actor.scale = Vector3.ONE * factor
	label_height = 0.17 + factor * 2.72
	number_label.position.y = label_height + body.position.y
	number_label.pixel_size = 0.0034 if count <= 2 else 0.0030

func start_step(direction: Vector3, fast := false) -> void:
	if direction.length_squared() < 0.0001:
		return
	travelling = true
	face_target = atan2(direction.x, direction.z)
	actor.begin_step(fast)

func finish_walk() -> void:
	travelling = false
	actor.marching = false
	face_target = CAMERA_YAW
	set_hop(0.0)

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(actor):
		return
	var height := label_height + body.position.y + actor.position.y - actor.floor_y
	if not is_equal_approx(number_label.position.y,height):
		number_label.position.y = height
	var current := actor.rotation.y
	if not is_zero_approx(angle_difference(current,face_target)):
		var yaw := rotate_toward(current,face_target,delta * (31.0 if travelling else 12.0))
		actor.rotation.y = wrapf(yaw,-PI,PI)

func set_active(enabled: bool) -> void:
	if enabled and not active and visible:
		actor.gesture(false, 1.05)
	active = enabled
	active_ring.visible = active
	number_label.modulate = Color("#FFF3A0") if active else Color.WHITE

func set_hop(progress: float) -> void:
	actor.stride(progress)
	var height := sin(clampf(progress, 0.0, 1.0) * PI) * (0.14 if actor.running else 0.075)
	body.position.y = height
	number_label.position.y = label_height + height
