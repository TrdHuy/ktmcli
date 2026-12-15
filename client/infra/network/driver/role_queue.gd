extends RefCounted

# Each type gets its own slot every fifth render frame. Keep the records shared
# with network state so pre-spawn changes to buffs, life and gear are not lost.
const INTERVAL := 5
const WALK := 2
const RUN := 3
const SIT := 8
const DEATH := 10
var pending := []
var live := {}
var last_frame := -1

func clear():
	pending.clear()
	live.clear()
	last_frame = -1

func remove(id:int):
	live.erase(id)
	# An old arrival cannot recreate an actor after leaving and re-entering.
	for index in pending.size():
		if pending[index].get(1)==id:
			pending[index] = {}

static func equipment(row:Dictionary) -> Dictionary:
	return {"peer":row[1],"gear":row.appearance,"mounted":row[54],"forge":row.forge,"series":row.series}

func advance(frame:int,steering:Array) -> int:
	if frame==last_frame or frame%INTERVAL or pending.is_empty():
		return 0
	last_frame = frame
	var row:Dictionary = pending.pop_front()
	if not row:
		return 0
	var id:int = row[1]
	live[id] = true
	var spawn := {"peer":id,"spawn":Vector2(row[13],row[14]),"name":row[2],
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
	steering.append(event)
