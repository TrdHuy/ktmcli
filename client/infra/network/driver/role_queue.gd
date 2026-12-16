extends RefCounted

# Each type gets its own slot every fifth render frame. Keep the records shared
# with network state so pre-spawn changes to buffs, life and gear are not lost.
const INTERVAL := 5
const WALK := 2
const RUN := 3
const SIT := 8
const DEATH := 10
const BOT_DEATH_MS := 3000
var fallen_at := {}
var pending := []
var live := {}
var last_frame := -1

func clear():
	fallen_at.clear()
	pending.clear()
	live.clear()
	last_frame = -1

func remove(id:int):
	fallen_at.erase(id)
	live.erase(id)
	# An old arrival cannot recreate an actor after leaving and re-entering.
	for index in pending.size():
		if pending[index].get(1)==id:
			pending[index] = {}

static func equipment(row:Dictionary) -> Dictionary:
	return {"peer":row[1],"gear":row.appearance,"mounted":row[54],"forge":row.forge,"series":row.series}

func advance(frame:int,steering:Array,now:=-1) -> int:
	# Only the sprite leaves after the death animation. The role record waits
	# for the server's removal, and a new arrival may reuse its ID.
	if fallen_at:
		if now<0:
			now = Time.get_ticks_msec()
		for bot in fallen_at.keys():
			if now-fallen_at[bot]>=BOT_DEATH_MS:
				fallen_at.erase(bot)
				live.erase(bot)
				steering.append({"peer":bot,"leave":true})
	if frame==last_frame or frame%INTERVAL or pending.is_empty():
		return 0
	last_frame = frame
	var row:Dictionary = pending.pop_front()
	if not row:
		return 0
	var id:int = row[1]
	fallen_at.erase(id)
	live[id] = true
	var spawn := {"peer":id,"role_record":row,"spawn":Vector2(row[13],row[14]),"name":row[2],
		"sex":row[3],"hp":row[16],"speed":row[50],"direction":row[15]}
	if row[36]:
		spawn.buffs = row[36]
	steering.append(spawn)
	steering.append(equipment(row))
	return id

# The server sends an action and either a path or a single destination. A stall
# overrides both and deliberately bypasses the player camp update.
func loaded(reply:Dictionary,actors:Dictionary,player:bool,steering:Array):
	var id:int = reply[1]
	if not live.has(id) or not actors.has(id):
		return
	var row:Dictionary = actors[id]
	var stall:bool = player and row.get(33) is String and not row[33].is_empty()
	if player and not stall:
		row[51] = reply[9]
	var origin := Vector2(reply[2],reply[3])
	var dest := Vector2(reply[7],reply[8])
	var path:String = reply[6] if reply[6] is String else ""
	var event := {"peer":id,"direction":reply[4],"arrival":origin,"action":SIT if stall else reply[5]}
	if event.action in [WALK,RUN] and (path or (reply[7]!=-1 and reply[8]!=-1 and origin!=dest)):
		event.merge({"from":origin,"to":Vector2(-1,-1) if path else dest,"nodes":path,"walk":event.action==WALK})
	elif event.action==DEATH:
		event.hp = 0
		if not player:
			bot_death(id)
	steering.append(event)

func bot_death(id:int):
	if live.has(id) and not fallen_at.has(id):
		fallen_at[id] = Time.get_ticks_msec()
