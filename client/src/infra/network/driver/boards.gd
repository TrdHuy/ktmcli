extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const OPTIONS := {20:50064,21:50081,50:50124}
const TYPES := {50064:"song_jin_battle_ranking_info",50081:"faction_pvp_ranking_info",50124:"guild_war_report"}

static func decode(code:int,body:PackedByteArray):
	if code==26:
		var data = Proto.parse(PackedStringArray(["*team_battle_info"]),{1:[]},Proto.unwrap(body))
		return data if data and data[1] else null
	if not TYPES.has(code):
		return null
	return Proto.decode(TYPES[code],Proto.unwrap(body))

enum RoundState { NONE, PREPARING, START, END }

static func clone_team(row:Dictionary) -> Dictionary:
	# TeamBattleInfo.Clone retains the original member dictionary.
	return row.duplicate()
