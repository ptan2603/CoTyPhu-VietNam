class_name MatchSnapshot
extends RefCounted

# Read-only contract for later host broadcasts. No RPC or client apply yet.
static func capture(main: Node) -> Dictionary:
	var rows: Array[Dictionary] = []
	for player in main.player_manager.players:
		rows.append(player.to_dictionary())
	var turns = main.turn_manager
	var effects = main.property_effects
	return {
		"schema_version": 1,
		"players": rows,
		"active_player_id": main.player_manager.get_active_player().player_id,
		"turn": turns.turn_number,
		"round": turns.round_number,
		"state": int(turns.current_state),
		"mode": int(turns.game_mode),
		"time_limit_minutes": turns.time_limit_minutes,
		"elapsed_seconds": turns.elapsed_seconds,
		"time_expired": turns.time_expired,
		"finish_reason": turns.finish_reason,
		"owners": main.property_manager.property_owners.duplicate(true),
		"buildings": main.building_manager.building_levels.duplicate(true),
		"festival_tile": effects.festival_tile,
		"outages": effects.outages.duplicate(true),
		"storms": effects.storms.duplicate(true),
		"shields": effects.shields.duplicate(true),
		"coupons": effects.rent_coupons.duplicate(true),
		"inflation": effects.inflation.duplicate(true),
		"results": main.match_results.duplicate(true)
	}
