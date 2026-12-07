
class_name PlayerToken
extends Node3D

@onready var body: MeshInstance3D = $Body
@onready var number_label: Label3D = $NumberLabel

var player_data: PlayerData


func setup(data: PlayerData) -> void:
	player_data = data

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
	if active:
		number_label.modulate = Color("#FFF3A0")
	else:
		number_label.modulate = Color.WHITE
