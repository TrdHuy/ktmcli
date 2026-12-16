extends RefCounted

const Relations = preload("res://game/relations.gd")
const Opacity = preload("res://game/actors/opacity.gd")
const INTERVAL := Opacity.INTERVAL
var samples := {}
var serial := 0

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
	if not leader:
		var teammate:bool = session.members.has(id)
		if bot:
			if Relations.camp_enemy(session.get("camp",0),data.get(51,-1)):
				kind = "enemy"
		else:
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
		# A despawn and a new role can be delivered in a single packet batch.
		# Distinguish that lifetime from a periodic refresh of the same role.
		serial += 1
		samples[id] = {"serial":serial,"team":"","pk":0,"kind":"","icon":"","next":now+INTERVAL,"bot":bot,"leader":leader}
		return
	if now<previous.next:
		return
	var status := describe(id,data,session,allowed,leader,bot,previous)
	status.serial = previous.serial
	status.next = now+INTERVAL
	status.terrain_due = true
	status.bot = bot
	status.leader = leader
	samples[id] = status

# Terrain and header updates run on the same character tick. Consume it
# once at the rendered position, including when the model is off screen.
func apply_opacity(id:int,opacity:Opacity,now:int,point:Vector2,zones:PackedByteArray,side:int,writing:=false):
	var status = samples.get(id)
	if not status:
		# Standalone scenes can draw actors without online role records.
		opacity.sample(now,point,zones,side,writing)
	elif status.get("terrain_due",false):
		status.terrain_due = false
		opacity.apply_cell(point,zones,side)
	else:
		opacity.observe(point,writing)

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
