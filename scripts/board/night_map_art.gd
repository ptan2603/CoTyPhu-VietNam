extends RefCounted

const LOTUS = preload("res://assets/images/board/center/lotus_lantern.svg")
const REFERENCE = preload("res://assets/images/board/center/hoi_an_reference.png")
# Only clean image regions are sampled. Reference HUD, tiles, labels and pawns
# are never displayed as game UI or as part of the actual board.
const BACKDROP := """
shader_type canvas_item;
uniform sampler2D source: source_color, filter_linear, repeat_disable;
vec4 scene_slice(vec2 uv, vec4 bounds, vec4 sample_rect) {
	vec2 p = (uv - bounds.xy) / bounds.zw;
	vec2 ramp = smoothstep(vec2(0.0), vec2(0.14, 0.19), p) *
		(1.0 - smoothstep(vec2(0.85, 0.69), vec2(1.0), p));
	vec2 point = (sample_rect.xy + clamp(p, vec2(0.003), vec2(0.997)) * sample_rect.zw) / vec2(1296.0, 694.0);
	vec3 color = texture(source, point).rgb;
	return vec4(color, ramp.x * ramp.y);
}
void fragment() {
	vec3 night = mix(vec3(0.075, 0.115, 0.161), vec3(0.046, 0.077, 0.112), UV.y);
	vec4 left = scene_slice(UV, vec4(-0.06, -0.02, 0.59, 0.53), vec4(235.0, 62.0, 201.0, 95.0));
	vec4 right = scene_slice(UV, vec4(0.48, -0.02, 0.59, 0.53), vec4(871.0, 62.0, 194.0, 91.0));
	night = mix(night, left.rgb, left.a * 0.86);
	night = mix(night, right.rgb, right.a * 0.86);
	vec4 lantern_a = scene_slice(UV, vec4(0.013, 0.64, 0.123, 0.17), vec4(45.0, 463.0, 104.0, 93.0));
	vec4 lantern_b = scene_slice(UV, vec4(0.875, 0.69, 0.111, 0.15), vec4(1150.0, 520.0, 98.0, 44.0));
	night = mix(night, lantern_a.rgb, lantern_a.a * 0.78);
	night = mix(night, lantern_b.rgb, lantern_b.a * 0.74);
	COLOR = vec4(night, 1.0);
}
"""

const TEMPLE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D source: source_color, filter_linear, repeat_disable;
void fragment() {
	vec3 pixel = texture(source, (vec2(536.0, 249.0) + UV * vec2(235.0, 77.0)) / vec2(1296.0, 694.0)).rgb;
	float warmth = smoothstep(0.012, 0.075, pixel.r - pixel.b);
	vec2 edge = smoothstep(vec2(0.0), vec2(0.06), UV) * (1.0 - smoothstep(vec2(0.94), vec2(1.0), UV));
	ALBEDO = pixel;
	ALPHA = edge.x * edge.y * warmth;
}
"""

static func _material(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var result := ShaderMaterial.new()
	result.shader = shader
	result.set_shader_parameter("source", REFERENCE)
	return result

static func install_backdrop(game: Node, world: WorldEnvironment) -> void:
	if world == null or world.environment == null:
		return
	var sky := CanvasLayer.new()
	sky.layer = -10
	sky.name = "HoiAnBackdrop"
	game.add_child(sky)
	var base := ColorRect.new()
	base.color = Color("#101923")
	base.name = "NightPanorama"
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.material = _material(BACKDROP)
	sky.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.environment.background_mode = Environment.BG_CANVAS
	world.environment.background_canvas_max_layer = -10
	world.environment.background_color = Color("#101923")

static func add_temple(parent: Node3D) -> void:
	var temple := MeshInstance3D.new()
	temple.name = "HoiAnTempleArtwork"
	var plane := QuadMesh.new()
	plane.size = Vector2(4.35, 1.43)
	temple.mesh = plane
	temple.position = Vector3(0, 0.31, -1.50)
	temple.material_override = _material(TEMPLE)
	temple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(temple)
	_face_camera.call_deferred(temple)

static func _face_camera(mesh: MeshInstance3D) -> void:
	if is_instance_valid(mesh) and mesh.is_inside_tree():
		var camera := mesh.get_viewport().get_camera_3d()
		if is_instance_valid(camera):
			mesh.global_basis = camera.global_basis.orthonormalized()

static func add_lotus_lanterns(parent: Node3D) -> void:
	for i in range(6):
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := floori(i / 2.0)
		var flower := MeshInstance3D.new()
		flower.name = "LotusLantern%d" % (i + 1)
		var plane := PlaneMesh.new()
		var width := [0.61, 0.88, 0.70][row] as float
		plane.size = Vector2(width, width * 0.675)
		flower.mesh = plane
		flower.position = Vector3(side * [2.83, 3.36, 2.50][row], 0.056, [-1.18, 0.28, 2.78][row])
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = LOTUS
		flower.material_override = mat
		flower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(flower)
