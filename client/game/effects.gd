extends RefCounted

var symbols := {}
var active := {}
var visuals := {}

func reset():
	active.clear()
	visuals.clear()

func receive(skills:Dictionary,icons:Dictionary,event:Dictionary,now:int):
	var id:int = event[2]
	var asset:int = event[3]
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
	active[id] = {"id":id,"name":skill.Name,"level":event[6],"description":skill.FullDesc,
		"attributes":preload("res://game/effect_text.gd").describe(symbols,event.get(8,""),skill.get("ShortDesc","")),
		"icon":icons.get(skill.Icon,[]),"timed":not skill.IsArua and duration!=-1,
		"end":-1 if duration==-1 else now+duration*1000,"source":event}

func start(skills:Dictionary,icons:Dictionary,entries,now:int):
	reset()
	if entries is Array:
		for entry in entries:
			receive(skills,icons,{2:entry[1],3:0,4:entry[2],5:entry[3],6:entry[4],7:1,8:entry[6]},now)

static func clock(seconds:int) -> String:
	if seconds>=86400:
		return "%d ngày"%floori(seconds/86400.0)
	if seconds>=3600:
		return "%d giờ"%floori(seconds/3600.0)
	return "%d:%02d"%[floori(seconds/60.0),seconds%60]

func visible(now:int) -> Array:
	var result := []
	for key in visuals.keys():
		if visuals[key]!=-1 and now>=visuals[key]:
			visuals.erase(key)
	for key in active.keys():
		var effect:Dictionary = active[key]
		if effect.end!=-1 and now>=effect.end:
			active.erase(key)
			continue
		effect.timer = clock(ceili((effect.end-now)/1000.0)-1) if effect.timed else ""
		result.append(effect)
	return result
