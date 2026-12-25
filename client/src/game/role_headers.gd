extends RefCounted

const Background = preload("res://game/character_background.gd")
static var headers_core := KtmHeaders.new()
const DANGER := Background.Display.DANGER
const ENEMY := Background.Display.ENEMY

# ktmcore/scene: percentages, level lookups and the plate text, samples and
# anchors come from ktmcore state/headers. Colours and preferences stay here.
static func percent(current:int,maximum:int) -> int:
	return headers_core.percent(current,maximum)

static func mantle(value:int,levels:Array) -> Dictionary:
	var index:int = headers_core.mantle(value,PackedFloat64Array(levels.map(func(level): return level.RoleValue)))
	return levels[index] if index>=0 else {}

static func office(rank:int,levels:Array) -> Dictionary:
	var index:int = headers_core.office(rank,PackedInt64Array(levels.map(func(level): return level.ID)))
	return levels[index] if index>=0 else {}

# flags: [leader, show name, show hp, show mp]
static func plate(player:Dictionary,pos:Vector2,state:Dictionary,flags:Array) -> Dictionary:
	return headers_core.header(player,pos,state.focus,state.zoom,flags)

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
