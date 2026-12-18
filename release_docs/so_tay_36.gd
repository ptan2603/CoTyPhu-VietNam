extends Control
# F6 only. No profile lookup, file access, match session or network connection.
const RecordsPanel = preload("res://scripts/ui/offline_records_panel.gd")
const League = preload("res://scripts/core/league.gd")
var panel = RecordsPanel.new()

func _ready() -> void:
	var back := ColorRect.new()
	back.color=Color("#071821")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	panel.demo=true
	panel.mine="so-tay-tan".sha256_text().left(32)
	panel.book={"format":"NSCT-23","matches":[]}
	for scope in 3:
		for n in range(11,-1,-1):
			panel.book.matches.append(_example(scope,n))
	panel.closed.connect(func(): get_tree().quit())
	add_child(panel)
	panel._page(3)

func _example(scope: int, n: int) -> Dictionary:
	var win := scope==0 or n%4!=0
	var rows := []
	var totals := [5400+125*n if win else 3700,4130 if win else 4900]
	var fee := 430+35*n
	for i in 2:
		var stats := {}
		for metric in League.METRICS: stats[metric]=0
		stats.dice_rolls=21
		stats.doubles=1
		stats.rent_received=fee if i==0 else 0
		stats.rent_paid=fee if i==1 else 0
		stats.built=3 if i==0 else 1
		stats.hotels_built=1 if n==8 and i==0 else 0
		stats.festivals=1 if i==0 else 0
		stats.liquidated=1 if i==1 else 0
		var bot := i==1 and scope==2
		rows.append({"key":panel.mine if i==0 else "so-tay-mai".sha256_text().left(32),
			"seat":i,"name":"Tân" if i==0 else ("Máy 1" if bot else "Mai"),"face":i,
			"bot":bot,"out":false,"rank":1 if (i==0)==win else 2,
			"cash":totals[i]-2100,"total":totals[i],"lots":9-i,"hotels":stats.hotels_built,"stats":stats})
	if not win: rows.reverse()
	return {"id":("%d/%d"%[scope,n]).sha256_text().left(32),"scope":scope,"mode":5,
		"ended":1797500000-86400*(11-n)-scope*2000,"seconds":1250+30*n,"rounds":20,
		"rows":rows,"curve":[[0,1500,1500],[5,1920,2130],[10,3100,2510],[15,3600,3930],[20,totals[0],totals[1]]],
		"reason":"round_limit","highlights":{"city":n%5,"partial":false,
		"peaks":[[2,1,35,1 if scope!=2 else 0],[1,0,0,0]],
		"deals":[[0,18,1,0,39,fee],[1,12,0,-1,39,400],[2,14,0,-1,39,200],[3,17,1,-1,15,140],[1,4,1,-1,6,100]]}}

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.keycode:
		KEY_1,KEY_2,KEY_3: panel._change_scope(event.keycode-KEY_1)
		KEY_A: panel._page(3)
		KEY_G: panel._page(5)
		KEY_L: panel._open_history(0)
		KEY_ESCAPE: get_tree().quit()
		_: return
	get_viewport().set_input_as_handled()
