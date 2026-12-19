extends Control
# Compact isometric fallback for legacy saves, headless runs and online menus.
var state: Dictionary
var palette: Array[Color] = []
var photo: Texture2D

func setup(row: Dictionary) -> void:
	state = row.data.get("snapshot",row.data)
	for i in state.players.size():
		var color_index: int = row.data.roster[i].get("color_index",i) if row.online else i
		palette.append(NetworkManager.TOKEN_COLORS[color_index])
	if not row.picture.is_empty():
		var img := Image.new()
		if img.load_jpg_from_buffer(row.picture) == OK:
			photo = ImageTexture.create_from_image(img)
	mouse_filter = MOUSE_FILTER_IGNORE
	queue_redraw()

func _point(i: int) -> Vector2:
	var corners := [Vector2(0,1),Vector2(-1,0),Vector2(0,-1),Vector2(1,0)]
	var side := floori(i/10.0)
	return size*0.5 + corners[side].lerp(corners[(side+1)%4],(i%10)/10.0)*size*0.436

func _draw() -> void:
	if state.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0D1C2A"))
	if photo:
		var scale_factor := minf(size.x/photo.get_width(),size.y/photo.get_height())
		var target := photo.get_size()*scale_factor
		draw_texture_rect(photo,Rect2((size-target)/2.0,target),false)
		return
	var diamond := PackedVector2Array([Vector2(0,-1),Vector2(1,0),Vector2(0,1),Vector2(-1,0)])
	draw_colored_polygon(PackedVector2Array([_point(0),_point(10),_point(20),_point(30)]),Color("#14414A"))
	for i in 40:
		var p := _point(i)
		var shape := PackedVector2Array()
		for v in diamond: shape.append(p+v*size*(0.053 if i%10 == 0 else 0.041))
		var owner: int = state.owners.get(i,-1)
		var tint := Color("#F2B85E") if i%10 == 0 else Color("#F1E5C9")
		draw_colored_polygon(shape,palette[owner] if owner >= 0 else tint)
		var level: int = state.buildings.get(i,0)
		if level > 0:
			draw_line(p,p-Vector2(0,level*2+1),Color.WHITE,3.0)
	var grouped := {}
	for i in state.players.size():
		var player: Dictionary = state.players[i]
		if not player.is_bankrupt:
			var tile: int = player.tile_position
			if not grouped.has(tile): grouped[tile] = []
			grouped[tile].append(i)
	for tile in grouped:
		var seats: Array = grouped[tile]
		for n in seats.size():
			var point := _point(tile)*0.84 + size*0.08 + Vector2(11*(n-(seats.size()-1)*0.5),0)
			draw_circle(point,6,Color("#071324"),true,-1,true)
			draw_circle(point,4.5,palette[seats[n]],true,-1,true)
