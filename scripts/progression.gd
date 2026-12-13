class_name Progression
extends RefCounted

## "The Midnight League" career profile: respect points, wins and driver rank.
## Stored separately from the best-time records so either file can be reset
## without touching the other.

const SAVE_PATH: String = "user://savegame.cfg"

const RANKS: Array[Dictionary] = [
	{"name": "Rookie", "min_rp": 0},
	{"name": "Street Racer", "min_rp": 500},
	{"name": "Apex Chaser", "min_rp": 1500},
	{"name": "Night King", "min_rp": 3000},
]

static func rank_name(respect_points: int) -> String:
	var result := str(RANKS[0]["name"])
	for rank in RANKS:
		if respect_points >= int(rank["min_rp"]):
			result = str(rank["name"])
	return result


static func next_rank(respect_points: int) -> Dictionary:
	for rank in RANKS:
		if respect_points < int(rank["min_rp"]):
			return rank
	return {}


static func load_profile() -> Dictionary:
	var profile := {"respect_points": 0, "wins": 0}
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return profile
	profile["respect_points"] = maxi(0, int(config.get_value("profile", "respect_points", 0)))
	profile["wins"] = maxi(0, int(config.get_value("profile", "wins", 0)))
	return profile


static func save_profile(respect_points: int, wins: int) -> void:
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("profile", "respect_points", maxi(0, respect_points))
	config.set_value("profile", "wins", maxi(0, wins))
	config.save(SAVE_PATH)
