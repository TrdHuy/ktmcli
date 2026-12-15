extends RefCounted

const Relations = preload("res://game/relations.gd")
const INTERVAL := preload("res://game/actors/opacity.gd").INTERVAL
var samples := {}

func reset():
	samples.clear()

func remove(id:int):
	samples.erase(id)

# Only presentation uses this snapshot. Combat and movement read live state.
static func describe(id:int,data:Dictionary,session:Dictionary,allowed:bool,leader:bool,bot:bool,previous:Dictionary={}) -> Dictionary:
	var team := ""
	var pk := 0
	if not bot:
		if data.get(34,-1)!=-1:
			team = "Icon_Doitruong" if data.get(35,-1)==id else "Icon_Doivien"
		pk = clampi(session.pk_value if leader else data.get(11,0),0,4)
	var kind := ""
	var icon := "Other Icon"
	if not leader and not bot:
		var teammate:bool = session.members.has(id)
		var fighting:bool = session.duel_id==id or session.hostile.has(id)
		kind = Relations.classify(session.relation,data,allowed,fighting,teammate)
		if kind=="danger":
			# In this branch Unity changes only the name and HP colors.
			icon = previous.get("icon",icon)
		elif kind=="enemy":
			icon = "Enemy Icon"
		elif teammate:
			icon = "Teammate Icon"
	return {"team":team,"pk":pk,"kind":kind,"icon":icon}

func sample(id:int,data:Dictionary,session:Dictionary,allowed:bool,leader:bool,bot:bool,now:int):
	var previous:Dictionary = samples.get(id,{})
	if not previous:
		# ExecuteBackgroundWork waits once before the first update.
		samples[id] = {"team":"","pk":0,"kind":"","icon":"","next":now+INTERVAL}
		return
	if now<previous.next:
		return
	var status := describe(id,data,session,allowed,leader,bot,previous)
	status.next = now+INTERVAL
	samples[id] = status

func update(session:Dictionary,allowed:bool,now:int):
	sample(session.local_id,session.role_extra,session,allowed,true,false,now)
	for id in session.nearby:
		sample(id,session.nearby[id],session,allowed,false,false,now)
	for id in session.bot_headers:
		sample(id,session.bot_headers[id],session,allowed,false,true,now)
