extends "res://release_docs/ban_co_27.gd"

# Editor-only stress view. Keep all test changes inside the preview instance.
func _ready() -> void:
	super._ready()
	var hotels := actions[0].duplicate(0) as Button
	hotels.button_group = actions[0].button_group
	hotels.text = "5   Khách sạn"
	hotels.pressed.connect(present.bind(4))
	actions.append(hotels)
	bar.add_child(hotels)
	bar.move_child(hotels,4)
	var light := Button.new()
	light.text = "6   Ngày / đêm"
	light.pressed.connect(_change_hour)
	bar.add_child(light)
	bar.move_child(light,5)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE,7)
	_fit()

func _change_hour() -> void:
	var view = game.scenery
	view.hour = 1 if view.goal > 0.5 else 2
	view.set_round(1)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_5: present(4)
		elif event.keycode == KEY_6: _change_hour()
		else: super._unhandled_key_input(event)

func present(mode: int) -> void:
	if mode != 4:
		super.present(mode)
		return
	super.present(0)
	actions[0].set_pressed_no_signal(false)
	actions[4].set_pressed_no_signal(true)
	for id in 40:
		if BoardDataManager.get_tile(id).type != "property": continue
		var owner: int = id % game.player_manager.players.size()
		game.property_manager.property_owners[id] = owner
		game.player_manager.get_player(owner).add_property(id)
		game.building_manager.building_levels[id] = 4
		game.building_manager.update_building_model(id,false)
		game.property_effects._refresh(id)
	game.gameplay_feedback.sync_color_groups()
