extends RefCounted

const Relations = preload("res://game/relations.gd")
const VIEW := Rect2(-600,-600,1200,1200)
const NPC := Color("f5ff2e")
const MONSTER := Color("ee2eff")
const GATE := Color("60ff38")

static func marker(rows:Array,key:String,offset:Vector2,sprite:String,width:int,color:Color,title="",task:=0):
	if VIEW.has_point(offset):
		rows.append({"key":key,"offset":offset,"sprite":sprite,"width":width,"color":color,
			"name":title if title is String else "","task":task})

static func project(state:Dictionary,session:Dictionary,portals:Array,allowed:bool,pk:bool) -> Dictionary:
	if session.phase!="playing" or state.trial.actors:
		return {}
	var rows := []
	var result := {"anchor":state.get("anchor",state.focus),"focus":state.focus,"rows":rows,"allowed":allowed}
	if not allowed:
		return result
	var hero:Vector2 = state.hero.round()
	var flip := Vector2(1,-1)
	for gate in portals:
		marker(rows,"p%d"%gate[0],(Vector2(gate[2],gate[3])-hero)*flip,"Teleport Icon",250,GATE,gate[1])
	var tasks := {}
	if session.npc_states is Array:
		for row in session.npc_states:
			if not tasks.has(row[1]):
				tasks[row[1]] = row[2]
	for npc in session.residents.values():
		var task:int = tasks.get(npc[2],0)
		if npc[9] or task:
			marker(rows,"n%d"%npc[1],(Vector2(npc[5],npc[6])-hero)*flip,"NPC Minimap" if npc[9] else "",
				100,NPC,npc[3] if npc[9] else "",task)
	for point in session.gather_points.values():
		marker(rows,"g%d"%point[1],(Vector2(point[4],point[5])-hero)*flip,"GrowPoint Icon",30,Color("8fff2e"))
	for monster in session.monsters.values():
		if monster[9]<=0:
			continue
		var offset := (Vector2(monster[6],monster[7])-hero)*flip
		if not VIEW.has_point(offset):
			continue
		if monster[17]==10:
			marker(rows,"m%d"%monster[1],offset,"NPC Minimap",100,NPC,monster[2])
		else:
			marker(rows,"m%d"%monster[1],offset,"Monster Icon",30,MONSTER)
	var positions := {}
	for player in state.players:
		positions[player.id] = player.pos-state.focus
	for actors in [session.nearby,session.bot_headers]:
		for id in actors:
			var actor:Dictionary = actors[id]
			var offset:Vector2 = positions.get(id,(Vector2(actor[13],actor[14])-hero)*flip)
			if not VIEW.has_point(offset):
				continue
			var team:bool = session.members.has(id)
			var duel:bool = session.duel_id==id or session.hostile.has(id)
			var relation := Relations.classify(session.relation,actor,pk,duel,team)
			var icon := "Other Icon"
			if relation=="enemy":
				icon = "Enemy Icon"
			elif team:
				icon = "Teammate Icon"
			marker(rows,"r%d"%id,offset,icon,50,Color("2ebdff"))
	marker(rows,"self",Vector2.ZERO,"Leader Icon",50,Color.WHITE)
	return result
