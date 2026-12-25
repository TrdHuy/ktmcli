extends RefCounted

const Display = preload("res://game/actors/character_display.gd")
const Relations = preload("res://game/relations.gd")
const Opacity = preload("res://game/actors/opacity.gd")
const INTERVAL := Opacity.INTERVAL
var samples := {}
var serial := 0

# The scene prewarms leader, player and bot separately. New slots always
# precede returned ones in the FIFO. Only a previously started instance
# delays its header by a frame. Body and combat updates are independent.
class Activations:
	var idle:Array[Display] = []
	var count:int
	var fresh:int
	var limit:int
	var leader:bool

	func _init(initial:int,maximum:int,local:=false):
		leader = local
		count = initial
		fresh = initial
		limit = maximum
		for i in initial:
			idle.append(Display.new(leader))

	func next_reused() -> bool:
		return not idle.is_empty() and fresh==0

	func retire(display:Display):
		display.clear()
		idle.append(display)

	func take() -> Display:
		if idle:
			var display := idle.pop_front() as Display
			if fresh:
				fresh -= 1
			else:
				display.activate(leader)
			return display
		if count>=limit:
			return null
		count += 1
		return Display.new(leader)

var groups := [Activations.new(1,5,true),Activations.new(5,1000),Activations.new(5,1000)]
var exhausted := false

func reset():
	for id in samples.keys():
		remove(id)

# Return the retired lifetime once. A duplicate release cannot deliver a
# second destruction notice or put the same activation back in the FIFO.
func remove(id:int) -> int:
	if not samples.has(id):
		return 0
	var previous:Dictionary = samples[id]
	groups[previous.group].retire(previous.display)
	samples.erase(id)
	return previous.serial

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
	var display:Display = previous.get("display")
	if not display:
		display = Display.new(leader)
	if not leader:
		display.refresh_peer(kind)
	return {"team":team,"pk":pk,"kind":kind,"icon":icon,"display":display}

func sample(id:int,data:Dictionary,session:Dictionary,allowed:bool,leader:bool,bot:bool,now:int):
	var previous:Dictionary = samples.get(id,{})
	if not previous or previous.bot!=bot or previous.leader!=leader:
		# ExecuteBackgroundWork waits once before the first update.
		# A despawn and a new role can be delivered in a single packet batch.
		# Distinguish that lifetime from a periodic refresh of the same role.
		remove(id)
		var group := 0 if leader else (2 if bot else 1)
		var pool:Activations = groups[group]
		var reused := pool.next_reused()
		var display := pool.take()
		if not display:
			exhausted = true
			return
		serial += 1
		samples[id] = {"display":display,"group":group,"serial":serial,"team":"","pk":0,"kind":"","icon":"","next":now+INTERVAL,"bot":bot,"leader":leader}
		if reused:
			samples[id].activation = Engine.get_process_frames()+1
		return
	if previous.has("activation") and Engine.get_process_frames()>=previous.activation:
		previous.erase("activation")
	if now<previous.next:
		return
	var status := describe(id,data,session,allowed,leader,bot,previous)
	status.serial = previous.serial
	status.group = previous.group
	if previous.has("activation"):
		status.activation = previous.activation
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

func update(session:Dictionary,allowed:bool,now:int,players=null):
	exhausted = false
	sample(session.local_id,session.role_extra,session,allowed,true,false,now)
	var live := 1
	for id in session.nearby:
		if id!=session.local_id and (players==null or players.has(id)):
			sample(id,session.nearby[id],session,allowed,false,false,now)
			live += 1
	# Match the header lookup: role data takes precedence over a bot row.
	for id in session.bot_headers:
		if id!=session.local_id and not session.nearby.has(id) and (players==null or players.has(id)):
			sample(id,session.bot_headers[id],session,allowed,false,true,now)
			live += 1

	# A network record can predate its spawn or outlive the visual bot.
	if exhausted or samples.size()>live:
		for id in samples.keys():
			if id==session.local_id:
				continue
			var gone:bool = not session.nearby.has(id) and not session.bot_headers.has(id)
			if gone or (players!=null and not players.has(id)):
				remove(id)
