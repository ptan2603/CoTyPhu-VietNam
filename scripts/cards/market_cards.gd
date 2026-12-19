extends RefCounted
const City=preload("res://scripts/core/city_events.gd")
const CHOICES:={"taxi":["−4","−3","−2","−1","+1","+2","+3","+4"],"box":["Hộp 1","Hộp 2","Hộp 3"],"invest":["Bỏ qua","Góp $100"],"reverse":["Giữ $100","Gieo thử"]}
const ROUTES:=["rewind","taxi","flight"]

static func count_for(action:String)->int:
	return CHOICES.get(action,["OK"]).size()

static func destination(game:Node,p:PlayerData,action:String,index:int)->int:
	if action=="rewind": return City.origin
	if action=="taxi": return posmod(p.tile_position+int([-4,-3,-2,-1,1,2,3,4][index]),40)
	for id in City.land():
		if game.property_manager.get_owner_id(id)<0: return id
	return -1

static func fine(game:Node,p:PlayerData)->int:
	var fee:=0
	for id in p.owned_properties: fee+=25*game.building_manager.get_level(id)
	return mini(fee,200)

static func resolve(game:Node,p:PlayerData,action:String,index:int)->String:
	var cash:=0
	var title:=""
	var effects=game.property_effects
	var builds=game.building_manager
	match action:
		"luck_roll":
			var points:=randi_range(1,6)
			cash=50*points
			title="Thử vận may · %d điểm"%points
		"box":
			var prizes:=[50,150,300]
			prizes.shuffle()
			cash=prizes[index]
			title="Hộp quà %d"%(index+1)
		"invest":
			if index==0: return "Đã bỏ qua đầu tư"
			if not p.remove_money(100): return "Không đủ $100 để đầu tư"
			if randi_range(0,1)==0: return "Đầu tư mất $100"
			title="Đã góp $100 · Nhận lại"
			cash=250
		"lottery":
			title="Trúng vé số"
			cash=randi_range(100,500)
		"reverse":
			title="Giữ tiền"
			cash=100
			if index==1:
				var face:=randi_range(1,6)
				title="Đảo chiều · %d điểm"%face
				cash=200*floori((face-1)/2.0)
		"relief":
			title="Quỹ cứu trợ"
			cash=250 if p.money<300 else 50
		"savings":
			title="Lãi tiết kiệm"
			cash=mini(200,floori(p.money*0.1))
		"lucky":
			title="Lì xì"
			cash=[88,168,288].pick_random()
		"damage":
			var sites:=[]
			for id in p.owned_properties:
				if builds.get_level(id)>0: sites.append(id)
			if sites.is_empty(): return "Không có công trình bị ảnh hưởng"
			var id:int=sites.pick_random()
			if effects.shields.erase(id) or City.spend(p.player_id,"gold") or City.spend(p.player_id,"insurance"):
				return "Đã chặn sự cố công trình"
			var level:int=builds.get_level(id)-1
			if level==0: builds.building_levels.erase(id)
			else: builds.building_levels[id]=level
			builds.update_building_model(id)
			builds.building_changed.emit(id)
			return "%s giảm một cấp"%BoardDataManager.get_tile(id).name
		"squall":
			var hit:=0
			for id in City.land().slice(0,3):
				var owner:int=game.property_manager.get_owner_id(id)
				if effects.shields.erase(id) or City.spend(owner,"gold"): continue
				effects.storms[id]=maxi(effects.storms.get(id,0),game.turn_manager.round_number+2)
				hit+=1
			effects.sync_visuals()
			return "Bão tại %d ô · Thuê −50%% trong 2 vòng"%hit
		_: return ""
	p.add_money(cash)
	return "%s · +$%d"%[title,cash]
