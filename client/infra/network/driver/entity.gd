extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")

const PORTAL_OUT_OF_RANGE := 5
const POINTS := {
	"c2_g_sprite_change_action": [2, 3],
	"c2_g_use_skill": [4, 5],
	"g2_c_bullet_explode": [3, 4],
	"g2_c_create_bullet": [3, 4, 5, 6],
	"g2_c_show_debug_object": [1, 2],
	"g2_c_sprite_change_action": [3, 4],
	"g2_c_use_skill": [4, 5],
	"g2_c_use_skill_result": [2, 3],
	"monster_realive_data": [2, 3],
	"scmap_change": [4, 5],
	"sprite_move_data": [2, 3, 4, 5],
	"sprite_notify_other_move_data": [2, 3, 4, 5],
	"sprite_position_data": [3, 4],
	"sprite_stop_move": [2, 3],
	"trap_role": [3, 4],
}

# ktmcore/scene: packet points, team size, item author, reputation and skill
# level and cooldown come from ktmcore. Debug descriptions stay here.
static func positions(name:String,fields:Dictionary) -> Array[Vector2]:
	var points:Array[Vector2] = []
	points.assign(Core.route("scene",&"KtmSceneEvents","entity positions",func(core): return core.positions(name,fields),
		script_positions.bind(name,fields)))
	return points

static func creator(item:Dictionary) -> String:
	return Core.route("scene",&"KtmSceneEvents","entity creator",func(core): return core.creator(item),script_creator.bind(item))

static func level(skill:Dictionary) -> int:
	return Core.route("scene",&"KtmSceneEvents","skill level",func(core): return core.skill_level(skill[3],skill[6]),
		script_level.bind(skill))

static func cooling(skill:Dictionary,server_ticks:int) -> bool:
	return Core.route("scene",&"KtmSceneEvents","skill cooling",func(core): return core.skill_cooling(skill[4],skill[5],server_ticks),
		script_cooling.bind(skill,server_ticks))

static func reputation(record:Dictionary) -> Vector2i:
	return Core.route("scene",&"KtmSceneEvents","reputation",func(core): return core.reputation(int(record[1])),
		script_reputation.bind(record))

static func members(team:Dictionary):
	return Core.route("scene",&"KtmSceneEvents","team members",func(core): return core.members(team),script_members.bind(team))

static func script_positions(name:String,fields:Dictionary) -> Array[Vector2]:
	var tags:Array = POINTS.get(name,[])
	var result:Array[Vector2] = []
	for i in range(0,tags.size(),2):
		result.append(Vector2(fields[tags[i]],fields[tags[i+1]]))
	return result

static func script_creator(item:Dictionary) -> String:
	return item[14].get(3,"") if item[14]!=null else ""

static func script_level(skill:Dictionary) -> int:
	return (skill[3]+skill[6])&255 if skill[3]>0 else 0

static func script_cooling(skill:Dictionary,server_ticks:int) -> bool:
	return skill[5]>server_ticks-skill[4]

static func script_reputation(record:Dictionary) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(int(record[1])/100,int(record[1])%100)

static func script_members(team:Dictionary):
	return team[3].size() if team[3]!=null else null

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
