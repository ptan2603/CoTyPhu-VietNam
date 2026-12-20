extends RefCounted
# Optional HTML5 host adapter. A display label is never a login or a network credential.
static func display_name(fallback: String) -> String:
	if not OS.has_feature("web"): return fallback
	var bridge = JavaScriptBridge.get_interface("CoTyPhuHost")
	if bridge == null: return fallback
	var value: Variant = bridge.displayName
	if not value is String: return fallback
	var clean := preload("res://scripts/core/offline_records.gd").clean_name(value)
	return fallback if clean.is_empty() else clean

static func ready() -> void:
	if not OS.has_feature("web"): return
	var bridge = JavaScriptBridge.get_interface("CoTyPhuHost")
	if bridge != null: bridge.ready()
