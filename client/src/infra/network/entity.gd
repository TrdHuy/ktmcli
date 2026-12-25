extends RefCounted

static var scene_events_core := KtmSceneEvents.new()

const PORTAL_OUT_OF_RANGE := 5

# ktmcore/scene: packet points, team size, item author, reputation and skill
# level and cooldown come from ktmcore. Debug descriptions stay here.
static func positions(name:String,fields:Dictionary) -> Array[Vector2]:
	var points:Array[Vector2] = []
	points.assign(scene_events_core.positions(name,fields))
	return points

static func creator(item:Dictionary) -> String:
	return scene_events_core.creator(item)

static func level(skill:Dictionary) -> int:
	return scene_events_core.skill_level(skill[3],skill[6])

static func cooling(skill:Dictionary,server_ticks:int) -> bool:
	return scene_events_core.skill_cooling(skill[4],skill[5],server_ticks)

static func reputation(record:Dictionary) -> Vector2i:
	return scene_events_core.reputation(int(record[1]))

static func members(team:Dictionary):
	return scene_events_core.members(team)

static func describe(kind:String,record:Dictionary) -> String:
	match kind:
		"buffer_data":
			return "ID: %d"%record[1]
		"goods_data":
			return "BagIndex = %d, ItemID = %d, Count = %d"%[record[11],record[2],record[9]]
		"client_lua_packet":
			return "ID: %d, Total Int-Params: %d, Total Str-Params: %d"%[record[1],record[2].size() if record[2]!=null else 0,record[3].size() if record[3]!=null else 0]
	return ""

# Both operands here are DateTime ticks. The live skill bar has a separate
# server-millisecond clock and must never compare against local DateTime.
static func cooldown_over(change:Dictionary,local_ticks:int) -> bool:
	return local_ticks-change[2]>=change[3]
