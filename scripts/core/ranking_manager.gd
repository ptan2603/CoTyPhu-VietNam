class_name RankingManager
extends RefCounted

static func build_results(players: Node, properties: PropertyManager, buildings: BuildingManager, station_winner: int = -1) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for player in players.players:
		var value: int = 0
		var count: int = 0
		var houses: int = 0
		var hotels: int = 0
		var residential: int = 0
		for tile_id in range(40):
			if properties.get_owner_id(tile_id) != player.player_id:
				continue
			count += 1
			value += properties.get_asset_value(tile_id)
			if str(BoardDataManager.get_tile(tile_id).get("type", "")) == "property":
				residential += 1
				var level: int = buildings.get_level(tile_id)
				if level == BuildingManager.HOTEL_LEVEL:
					hotels += 1
				else:
					houses += level
		rows.append({"id": player.player_id, "character_id": player.character_id, "name": player.player_name,
			"cash": player.money, "asset_value": value, "total": player.money + value,
			"property_count": count, "residential_count": residential, "houses": houses,
			"hotels": hotels, "bankrupt": player.is_bankrupt, "stats": player.stats.duplicate(true)})
	if station_winner >= 0:
		for row in rows:
			row["rank"] = 1 if int(row["id"]) == station_winner else 2
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a["rank"]) < int(b["rank"]))
		return rows
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return compare(a, b) < 0)
	for i in range(rows.size()):
		rows[i]["rank"] = rows[i - 1]["rank"] if i > 0 and compare(rows[i - 1], rows[i]) == 0 else i + 1
	return rows

static func compare(a: Dictionary, b: Dictionary) -> int:
	if a["bankrupt"] != b["bankrupt"]:
		return 1 if a["bankrupt"] else -1
	if a["bankrupt"]:
		for key in ["bankruptcy_round", "bankruptcy_turn"]:
			var av: int = int(a["stats"][key])
			var bv: int = int(b["stats"][key])
			if av != bv:
				return -1 if av > bv else 1
		return 0
	for key in ["total", "cash", "property_count"]:
		if a[key] != b[key]:
			return -1 if a[key] > b[key] else 1
	return 0
