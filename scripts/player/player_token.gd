
class_name PlayerToken
extends Node3D

@onready var body: MeshInstance3D = $Body
@onready var number_label: Label3D = $NumberLabel

var player_data: PlayerData
var body_origin: Vector3
var label_origin: Vector3
var active_ring: MeshInstance3D


func setup(data: PlayerData) -> void:
	player_data = data
	body_origin = body.position
	label_origin = number_label.position
	active_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.18
	ring_mesh.outer_radius = 0.24
	active_ring.mesh = ring_mesh
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color("#FFF3A0")
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	active_ring.material_override = ring_material
	active_ring.position.y = 0.035
	add_child(active_ring)
	active_ring.hide()

	var material := StandardMaterial3D.new()

	material.albedo_color = data.player_color

	material.shading_mode = \
		BaseMaterial3D.SHADING_MODE_UNSHADED

	body.material_override = material

	number_label.text = str(
		data.player_id + 1
	)

	number_label.modulate = Color.WHITE

	number_label.outline_modulate = Color.BLACK


func set_active(active: bool) -> void:
	if is_instance_valid(active_ring):
		active_ring.visible = active
	if active:
		number_label.modulate = Color("#FFF3A0")
	else:
		number_label.modulate = Color.WHITE


func set_hop(progress: float) -> void:
	var height: float = sin(clampf(progress, 0.0, 1.0) * PI) * 0.12
	body.position = body_origin + Vector3.UP * height
	number_label.position = label_origin + Vector3.UP * height
