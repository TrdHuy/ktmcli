extends RefCounted

const Core = preload("res://infra/network/driver/core_mode.gd")
const EffectText = preload("res://game/effect_text.gd")

# Reserved by the original client. A definition alone does not start a visual effect.
const LEVEL_UP := 100000
const RANK_UP := 100001
const TARGET := 100002

var symbols := {}
var active := {}
var visuals := {}
var initial := {}
var refresh_frames := 0
# ktmcore/gameplay: the strip, its timers and removals come from ktmcore
# gameplay/buffs Buffs. The host keeps the event dictionaries and icons, and
# rebuilds `active` from the core slots in place.
var mirror := Core.create("gameplay",&"KtmBuffs")
var sources := {}
var icon_table := {}

func native() -> bool:
	return mirror!=null and Core.mode("gameplay")=="native"

func describe() -> Callable:
	return func(attributes:String,summary:String): return EffectText.describe(symbols,attributes,summary)

# One slot dictionary as the script keeps it, from a core slot row.
func fill(effect:Dictionary,row:Array) -> Dictionary:
	effect.merge({"id":row[0],"level":row[1],"name":row[2],"description":row[3],"icon":icon_table.get(row[4],[]),
		"timer":row[5],"attributes":row[6],"timed":row[7],"end":row[8],"source":sources.get(row[0],{})},true)
	return effect

func adopt():
	var previous := active
	active = {}
	for row in mirror.slots():
		active[row[0]] = fill(previous.get(row[0],{}),row)
	visuals = mirror.visuals()
	for id in sources.keys():
		if not active.has(id):
			sources.erase(id)

func core_view(rows:Array) -> Array:
	return rows.map(func(row): return fill({},row))

func reset():
	if mirror:
		mirror.reset()
		sources.clear()
	script_reset()

func script_reset():
	active.clear()
	visuals.clear()
	initial.clear()
	refresh_frames = 0

func receive(skills:Dictionary,icons:Dictionary,event:Dictionary,now:int):
	if not mirror:
		script_receive(skills,icons,event,now)
		return
	icon_table = icons
	if mirror.receive(skills,event,now,describe()):
		sources[event[2]] = event
	if native():
		adopt()
		return
	script_receive(skills,icons,event,now)
	compare("receive")

func compare(part:String):
	var expected := active.values().map(func(effect): return effect.duplicate())
	Core.check("gameplay","effects "+part,[core_view(mirror.slots()),mirror.visuals()],[expected,visuals])

func script_receive(skills:Dictionary,icons:Dictionary,event:Dictionary,now:int):
	var id:int = event[2]
	var asset:int = event[3]
	if event[7] in [0,1] and initial.erase(id):
		active.erase(id)
	if event[7]==0:
		active.erase(id)
		visuals.erase(asset)
		return
	if event[7]!=1:
		return
	var remaining:int = -1 if event[5]==-1 else event[5]-now+event[4]
	if asset>0:
		visuals[asset] = -1 if remaining==-1 else now+remaining
	var skill:Dictionary = skills.get(str(id),{})
	if skill.is_empty():
		return
	@warning_ignore("integer_division")
	var duration:int = -1 if event[5]==-1 else remaining/1000
	if duration<=0 and duration!=-1:
		active.erase(id)
		return
	if not active.has(id):
		# Refreshing a live slot keeps the original level, icon and timer visibility.
		# Permanent effects never start the countdown and keep the prefab text.
		active[id] = {"id":id,"level":event[6],"description":skill.FullDesc,
			"icon":icons.get(skill.Icon,[]),"timer":"15:20" if not skill.IsArua else "",
			"timed":not skill.IsArua}
	var effect:Dictionary = active[id]
	effect.name = skill.Name
	effect.source = event
	effect.attributes = preload("res://game/effect_text.gd").describe(symbols,event.get(8,""),skill.get("ShortDesc",""))
	effect.end = -1 if duration==-1 else now+duration*1000

func start(skills:Dictionary,icons:Dictionary,entries,now:int):
	if not mirror:
		script_start(skills,icons,entries,now)
		return
	icon_table = icons
	sources.clear()
	if entries is Array:
		for entry in entries:
			sources[entry[1]] = start_event(entry)
	mirror.start(skills,entries,now,describe())
	if native():
		adopt()
		return
	script_start(skills,icons,entries,now)
	compare("start")

# The event the original builds for a saved effect row.
static func start_event(entry) -> Dictionary:
	return {2:entry[1],3:0,4:entry[2],5:entry[3],6:entry[4],7:1,8:entry[6]}

func script_start(skills:Dictionary,icons:Dictionary,entries,now:int):
	script_reset()
	if entries is Array:
		for entry in entries:
			script_receive(skills,icons,{2:entry[1],3:0,4:entry[2],5:entry[3],6:entry[4],7:1,8:entry[6]},now)

		# The initial refresh waits five frames. Live packets remain immediate.
		for key in active:
			initial[key] = true
		refresh_frames = 5

static func clock(seconds:int) -> String:
	return Core.route("gameplay",&"KtmBuffs","effects clock",func(core): return core.clock(seconds),script_clock.bind(seconds))

static func script_clock(seconds:int) -> String:
	if seconds>=86400:
		return "%d ngày"%floori(seconds/86400.0)
	if seconds>=3600:
		return "%d giờ"%floori(seconds/3600.0)
	return "%d:%02d"%[floori(seconds/60.0),seconds%60]

func visible(now:int) -> Array:
	if not mirror:
		return script_visible(now)
	var rows:Array = mirror.visible(now)
	if native():
		adopt()
		return rows.map(func(row): return active[row[0]])
	var expected := script_visible(now)
	Core.check("gameplay","effects visible",core_view(rows),expected.map(func(effect): return effect.duplicate()))
	compare("visible state")
	return expected

func script_visible(now:int) -> Array:
	var result := []
	if refresh_frames>0:
		refresh_frames -= 1
	elif initial:
		# Recalculate whole seconds at the end of the delayed refresh.
		for key in initial:
			if active.has(key) and active[key].end!=-1:
				var slot:Dictionary = active[key]
				var remaining:int = slot.source[4]+slot.source[5]-now
				slot.end = now+int(remaining/1000.0)*1000
		initial.clear()
	for key in visuals.keys():
		if visuals[key]!=-1 and now>=visuals[key]:
			visuals.erase(key)
	for key in active.keys():
		var effect:Dictionary = active[key]
		if effect.end!=-1 and now>=effect.end:
			active.erase(key)
			continue
		if initial.has(key):
			continue
		if effect.timed and effect.end!=-1:
			effect.timer = script_clock(ceili((effect.end-now)/1000.0)-1)
		result.append(effect)
	return result
