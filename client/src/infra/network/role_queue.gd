extends RefCounted

# Each type gets its own slot every fifth render frame. Keep the records shared
# with network state so pre-spawn changes to buffs, life and gear are not lost.
const INTERVAL := 5
const WALK := 2
const SIT := 8
var fallen_at := {}
var pending := []
var live := {}
var last_frame := -1
# ktmcore/scene: the C++ queue decides frame slots, corpses and movement.
var mirror := KtmRoleQueue.new()

func clear():
	mirror.clear()
	fallen_at.clear()
	pending.clear()
	live.clear()
	last_frame = -1

func push(row:Dictionary):
	pending.append(row)
	mirror.push(row[1])

func remove(id:int):
	mirror.remove(id)
	fallen_at.erase(id)
	live.erase(id)
	# An old arrival cannot recreate an actor after leaving and re-entering.
	for index in pending.size():
		if pending[index].get(1)==id:
			pending[index] = {}

static func equipment(row:Dictionary) -> Dictionary:
	return {"peer":row[1],"gear":row.appearance,"mounted":row[54],"forge":row.forge,"series":row.series}

func advance(frame:int,steering:Array,now:=-1) -> int:
	if now<0:
		now = Time.get_ticks_msec()
	var decided:Dictionary = mirror.advance(frame,now)
	for bot in decided.leave:
		fallen_at.erase(bot)
		live.erase(bot)
		steering.append({"peer":bot,"leave":true})
	if not decided.consumed:
		return 0
	last_frame = frame
	var row:Dictionary = pending.pop_front()
	if not decided.spawn:
		return 0
	spawn(row,steering)
	return row[1]

func spawn(row:Dictionary,steering:Array):
	var id:int = row[1]
	fallen_at.erase(id)
	live[id] = true
	var spawn := {"peer":id,"role_record":row,"spawn":Vector2(row[13],row[14]),"name":row[2],
		"sex":row[3],"hp":row[16],"speed":row[50],"direction":row[15]}
	if row[36]:
		spawn.buffs = row[36]
	steering.append(spawn)
	steering.append(equipment(row))

# The server sends an action and either a path or a single destination. A stall
# overrides both and deliberately bypasses the player camp update.
func loaded(reply:Dictionary,actors:Dictionary,player:bool,steering:Array):
	var id:int = reply[1]
	var row = actors.get(id)
	var stall:bool = row!=null and player and row.get(33) is String and not row[33].is_empty()
	var decided:Dictionary = mirror.loaded(reply,row!=null,player,stall,Time.get_ticks_msec())
	if decided.is_empty():
		return
	if player and not stall:
		row[51] = reply[9]
	var path:String = reply[6] if reply[6] is String else ""
	var event := {"peer":id,"direction":reply[4],"arrival":Vector2(reply[2],reply[3]),"action":decided.action}
	if decided.moving:
		event.merge({"from":Vector2(reply[2],reply[3]),"to":Vector2(-1,-1) if path else Vector2(reply[7],reply[8]),
			"nodes":path,"walk":decided.walk})
	elif decided.dead:
		event.hp = 0
		if not player and not fallen_at.has(id):
			fallen_at[id] = Time.get_ticks_msec()
	steering.append(event)

func bot_death(id:int):
	mirror.bot_death(id,Time.get_ticks_msec())
	if live.has(id) and not fallen_at.has(id):
		fallen_at[id] = Time.get_ticks_msec()
