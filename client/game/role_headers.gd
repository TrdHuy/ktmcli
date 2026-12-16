extends RefCounted

const Background = preload("res://game/character_background.gd")
const SELF := Color("2effb2")
const NORMAL := Color("2effd9")
const DANGER := Color("ff52df")
const ENEMY := Color("ff5200")
const LIFE := Color("2eff5f")

static func percent(current:int,maximum:int) -> int:
	@warning_ignore("integer_division")
	return clampi(current*100/maximum,0,100) if maximum>0 else 0

static func mantle(value:int,levels:Array) -> Dictionary:
	var best := {}
	var amount := value/10000.0
	for level in levels:
		if level.RoleValue<=amount and (not best or level.RoleValue>best.RoleValue):
			best = level
	return best

static func office(rank:int,levels:Array) -> Dictionary:
	for level in levels:
		if level.ID==rank:
			return level
	return {}

static func text(value) -> String:
	return value if value is String else ""

static func make(id:int,player:Dictionary,pos:Vector2,state:Dictionary,titles:Dictionary,offices:Array,mantles:Array,status:Dictionary,leader:bool,prefs:Array=[]) -> Dictionary:
	if not prefs:
		prefs = state.display
	var mounted:bool = player.get(54,false)
	var show_name:bool = leader or prefs[3]==0
	var kind:String = status.kind
	var tint:Color = DANGER if kind=="danger" else (ENEMY if kind=="enemy" else (SELF if leader else NORMAL))
	var pk:int = status.pk
	var team:String = status.team
	var anchor:Vector2 = state.focus+(pos-state.focus)*state.zoom
	var title:Dictionary = titles.get(str(int(player.get(64,-1))),{})
	var hp_sample := percent(player.get(16,0),player[17]) if player.get(17,0)!=0 else -1
	var mp_sample := percent(player.get(18,0),player[19]) if leader and player.get(19,0)!=0 else -1
	return {"id":id,"serial":status.get("serial",0),"leader":leader,"mounted":mounted,
		"point":anchor-Vector2(0,90 if mounted else 70)*state.zoom,
		"bubble":anchor-Vector2(0,130 if mounted else 120)*state.zoom,
		"name":text(player.get(2)) if show_name else "","color":tint,
		"title":text(player.get(57)) if show_name else "","guild":text(player.get(58)) if show_name else "",
		"personal":title.get("Text",""),"team":team,"pk":"PK %d"%pk if pk else "",
		"hp_sample":hp_sample,"mp_sample":mp_sample,
		"hp":maxi(hp_sample,0) if leader or prefs[4]==0 else -1,
		"hp_color":tint if kind in ["danger","enemy"] else LIFE,
		"mp":maxi(mp_sample,0) if leader else -1,
		"mantle":mantle(player.get(60,0),mantles),"office":office(player.get(62,-1),offices)}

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
