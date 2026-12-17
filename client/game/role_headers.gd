extends RefCounted

const Background = preload("res://game/character_background.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const DANGER := Background.Display.DANGER
const ENEMY := Background.Display.ENEMY

# ktmcore/scene: percentages, level lookups and the plate text, samples and
# anchors come from ktmcore state/headers. Colours and preferences stay here.
static func percent(current:int,maximum:int) -> int:
	return Core.route("scene",&"KtmHeaders","header percent",func(core): return core.percent(current,maximum),
		script_percent.bind(current,maximum))

static func mantle(value:int,levels:Array) -> Dictionary:
	return Core.route("scene",&"KtmHeaders","header mantle",func(core):
		var index:int = core.mantle(value,PackedFloat64Array(levels.map(func(level): return level.RoleValue)))
		return levels[index] if index>=0 else {},
		script_mantle.bind(value,levels))

static func office(rank:int,levels:Array) -> Dictionary:
	return Core.route("scene",&"KtmHeaders","header office",func(core):
		var index:int = core.office(rank,PackedInt64Array(levels.map(func(level): return level.ID)))
		return levels[index] if index>=0 else {},
		script_office.bind(rank,levels))

# flags: [leader, show name, show hp, show mp]
static func plate(player:Dictionary,pos:Vector2,state:Dictionary,flags:Array) -> Dictionary:
	return Core.route("scene",&"KtmHeaders","header plate",func(core):
		return core.header(player,pos,state.focus,state.zoom,flags),
		script_plate.bind(player,pos,state,flags))

static func script_plate(player:Dictionary,pos:Vector2,state:Dictionary,flags:Array) -> Dictionary:
	var mounted:bool = player.get(54,false)
	var show_name:bool = flags[0] or flags[1]
	var anchor:Vector2 = state.focus+(pos-state.focus)*state.zoom
	var hp_sample := script_percent(player.get(16,0),player[17]) if player.get(17,0)!=0 else -1
	var mp_sample := script_percent(player.get(18,0),player[19]) if flags[3] and player.get(19,0)!=0 else -1
	return {"point":anchor-Vector2(0,90 if mounted else 70)*state.zoom,
		"bubble":anchor-Vector2(0,130 if mounted else 120)*state.zoom,
		"name":text(player.get(2)) if show_name else "",
		"title":text(player.get(57)) if show_name else "","guild":text(player.get(58)) if show_name else "",
		"hp_sample":hp_sample,"mp_sample":mp_sample,
		"hp":maxi(hp_sample,0) if flags[0] or flags[2] else -1,
		"mp":maxi(mp_sample,0) if flags[3] else -1}

static func script_percent(current:int,maximum:int) -> int:
	@warning_ignore("integer_division")
	return clampi(current*100/maximum,0,100) if maximum>0 else 0

static func script_mantle(value:int,levels:Array) -> Dictionary:
	var best := {}
	var amount := value/10000.0
	for level in levels:
		if level.RoleValue<=amount and (not best or level.RoleValue>best.RoleValue):
			best = level
	return best

static func script_office(rank:int,levels:Array) -> Dictionary:
	for level in levels:
		if level.ID==rank:
			return level
	return {}

static func text(value) -> String:
	return value if value is String else ""

static func make(id:int,player:Dictionary,pos:Vector2,state:Dictionary,titles:Dictionary,offices:Array,mantles:Array,status:Dictionary,leader:bool,prefs:Array=[]) -> Dictionary:
	if not prefs:
		prefs = state.display
	var display = status.get("display")
	if not display:
		display = Background.Display.new(leader)
		if not leader:
			display.refresh_peer(status.kind)
	var pk:int = status.pk
	var team:String = status.team
	var title:Dictionary = titles.get(str(int(player.get(64,-1))),{})
	var row := plate(player,pos,state,[leader,prefs[3]==0,prefs[4]==0,display.show_mp])
	var mounted:bool = player.get(54,false)
	row.merge({"id":id,"serial":status.get("serial",0),"leader":leader,"mounted":mounted,
		"color":display.name_color,"personal":title.get("Text",""),"team":team,"pk":"PK %d"%pk if pk else "",
		"hp_color":display.hp_color,"mantle":mantle(player.get(60,0),mantles),"office":office(player.get(62,-1),offices)})
	return row

static func project(state:Dictionary,session:Dictionary,titles:Dictionary,allowed:bool,offices:Array=[],mantles:Array=[]) -> Array:
	if session.phase!="playing" or state.trial.actors:
		return []
	var rows := []
	var me:Dictionary = session.role_extra.duplicate()
	me[2] = state.title
	me[11] = session.pk_value
	me[54] = session.riding
	me[60] = session.wealth
	me[64] = session.chosen
	if state.vitals:
		me[16] = state.vitals.values[0]
		me[17] = state.vitals.limits[0]
		me[18] = state.vitals.values[1]
		me[19] = state.vitals.limits[1]
	var samples:Dictionary = state.get("role_status",{})
	var own:Dictionary = samples.get(session.local_id,{})
	if not own:
		own = Background.describe(session.local_id,me,session,allowed,true,false)
	if not own.has("activation"):
		rows.append(make(session.local_id,me,state.focus,state,titles,offices,mantles,own,true))
	for entry in state.players:
		var id:int = entry.id
		var bot:bool = not session.nearby.has(id)
		var data:Dictionary = session.bot_headers.get(id,{}) if bot else session.nearby[id]
		if data.is_empty():
			continue
		var status:Dictionary = samples.get(id,{})
		if status.has("activation") or (state.has("role_status") and not status):
			continue
		if not status:
			status = Background.describe(id,data,session,allowed,false,bot)
		rows.append(make(id,data,entry.pos,state,titles,offices,mantles,status,false,entry.get("prefs",state.display)))
	return rows
