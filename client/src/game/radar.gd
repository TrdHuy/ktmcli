extends RefCounted

const Background = preload("character_background.gd")
const VIEW := Rect2(-600,-600,1200,1200)
const NPC := Color("f5ff2e")
const MONSTER := Color("ee2eff")
const GATE := Color("60ff38")

static func marker(result:Dictionary,key:String,offset:Vector2,sprite:String,width:int,color:Color,title="",task:=0,icon_size:=Vector2.ZERO):
	result.tasks[key] = task
	if VIEW.has_point(offset) and (sprite or title or task):
		result.rows.append({"key":key,"offset":offset,"sprite":sprite,"width":width,"color":color,
			"icon_size":icon_size if icon_size!=Vector2.ZERO else Vector2.ONE*width,
			"name":title if title is String else "","task":task})

static func role(result:Dictionary,key:String,offset:Vector2,icon:String,title,display):
	marker(result,key,offset,icon if display.map_icon else "",int(display.map_size.x),
			display.map_color,title if display.map_name else "",0,display.map_size)

# visits: monster ID to the actor of its current visit. A walking monster gets a new
# row every frame, so the row cannot tell a new monster from a moving one.
static func project(state:Dictionary,session:Dictionary,portals:Array,allowed:bool,pk:bool,visits:={}) -> Dictionary:
	if session.phase!="playing" or state.trial.actors:
		return {}
	var result := {"anchor":state.get("anchor",state.focus),"focus":state.focus,"rows":[],"allowed":allowed,"tasks":{},"sources":{}}
	var hero:Vector2 = state.hero.round()
	var sample:Vector2 = state.get("map_point",hero)
	result.world_position = "%d,%d"%[sample.x,sample.y] if session.get("gm_auth",0)==1 else ""
	if not allowed:
		return result
	var flip := Vector2(1,-1)
	for gate in portals:
		marker(result,"p%d"%gate[0],(Vector2(gate[2],gate[3])-hero)*flip,"Teleport Icon",250,GATE,gate[1])
	var tasks := {}
	if session.npc_states is Array:
		for row in session.npc_states:
			if not tasks.has(row[1]):
				tasks[row[1]] = row[2]
	for npc in session.residents.values():
		var task:int = npc.get("scene_task",tasks.get(npc[2],0))
		var key := "n%d"%npc[1]
		result.sources[key] = npc
		marker(result,key,(Vector2(npc[5],npc[6])-hero)*flip,"NPC Minimap" if npc[9] else "",
				100,NPC,npc[3] if npc[9] else "",task)
	for point in session.gather_points.values():
		var key := "g%d"%point[1]
		result.sources[key] = point
		marker(result,key,(Vector2(point[4],point[5])-hero)*flip,"GrowPoint Icon",30,Color("8fff2e"),"",point.get("scene_task",0))
	for zone in session.get("zones",{}).values():
		if zone.get("scene_task",0):
			var key := "z%d"%zone[1]
			result.sources[key] = zone
			marker(result,key,(Vector2(zone[2],zone[3])-hero)*flip,"",0,Color.WHITE,"",zone.scene_task)
	for monster in session.monsters.values():
		if monster[9]<=0:
			continue
		var offset := (Vector2(monster[6],monster[7])-hero)*flip
		var key := "m%d"%monster[1]
		result.sources[key] = visits.get(monster[1],monster)
		var task:int = monster.get("scene_task",0)
		if monster.get(17,0)==10:
			marker(result,key,offset,"NPC Minimap",100,NPC,monster.get(2,""),task)
		else:
			marker(result,key,offset,"Monster Icon",30,MONSTER,"",task)
	var samples:Dictionary = state.get("role_status",{})
	var positions := {}
	for player in state.players:
		positions[player.id] = player.pos-state.focus
	for actors in [session.nearby,session.bot_headers]:
		for id in actors:
			var key := "r%d"%id
			if result.sources.has(key):
				continue
			var status:Dictionary = samples.get(id,{})
			if status.has("activation") or (state.has("role_status") and not status):
				continue
			result.sources[key] = status.get("serial",0)
			var actor:Dictionary = actors[id]
			var offset:Vector2 = positions.get(id,(Vector2(actor[13],actor[14])-hero)*flip)
			if not VIEW.has_point(offset):
				result.tasks[key] = 0
				continue
			if not status:
				status = Background.describe(id,actor,session,pk,false,not session.nearby.has(id))
			role(result,key,offset,status.icon,actor.get(2,""),status.display)
	var own:Dictionary = samples.get(session.get("local_id",0),{})
	if not own.has("activation"):
		result.sources.self = own.get("serial",0)
		role(result,"self",Vector2.ZERO,"Leader Icon",state.get("title",""),own.display if own else Background.Display.new(true))
	return result
