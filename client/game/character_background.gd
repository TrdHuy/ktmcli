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
	if not previous or previous.bot!=bot or previous.leader!=leader:
		# ExecuteBackgroundWork waits once before the first update.
		samples[id] = {"team":"","pk":0,"kind":"","icon":"","next":now+INTERVAL,"bot":bot,"leader":leader}
		return
	if now<previous.next:
		return
	var status := describe(id,data,session,allowed,leader,bot,previous)
	status.next = now+INTERVAL
	status.bot = bot
	status.leader = leader
	samples[id] = status

func update(session:Dictionary,allowed:bool,now:int):
	sample(session.local_id,session.role_extra,session,allowed,true,false,now)
	var live := 1
	for id in session.nearby:
		if id!=session.local_id:
			sample(id,session.nearby[id],session,allowed,false,false,now)
			live += 1
	# Match the header lookup: role data takes precedence over a bot row.
	for id in session.bot_headers:
		if id!=session.local_id and not session.nearby.has(id):
			sample(id,session.bot_headers[id],session,allowed,false,true,now)
			live += 1

	# The network can retire a pending role before its scene node is added.
	# In that case there is no node removal callback to clear its snapshot.
	if samples.size()>live:
		for id in samples.keys():
			if id!=session.local_id and not session.nearby.has(id) and not session.bot_headers.has(id):
				remove(id)
