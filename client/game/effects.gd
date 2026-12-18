extends RefCounted

# Reserved by the original client. A definition alone does not start a visual effect.
const LEVEL_UP := 100000
const RANK_UP := 100001
const TARGET := 100002

var symbols := {}
var active := {}
var visuals := {}
var initial := {}
var refresh_frames := 0

func reset():
	active.clear()
	visuals.clear()
	initial.clear()
	refresh_frames = 0

func receive(skills:Dictionary,icons:Dictionary,event:Dictionary,now:int):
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
	reset()
	if entries is Array:
		for entry in entries:
			receive(skills,icons,{2:entry[1],3:0,4:entry[2],5:entry[3],6:entry[4],7:1,8:entry[6]},now)

		# The initial refresh waits five frames. Live packets remain immediate.
		for key in active:
			initial[key] = true
		refresh_frames = 5

static func clock(seconds:int) -> String:
	if seconds>=86400:
		return "%d ngày"%floori(seconds/86400.0)
	if seconds>=3600:
		return "%d giờ"%floori(seconds/3600.0)
	return "%d:%02d"%[floori(seconds/60.0),seconds%60]

func visible(now:int) -> Array:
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
			effect.timer = clock(ceili((effect.end-now)/1000.0)-1)
		result.append(effect)
	return result
