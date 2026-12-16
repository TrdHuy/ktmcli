extends RefCounted

const Core = preload("res://game/draw_core.gd")
var bridge := Core.create()

const SIGNS := ["Kim","Mộc","Thủy","Hỏa","Thổ"]
var start := 0
var target := 0
var total := 0
var walked := 0.0
var speed := 0.0
var life := 0.0
var snap := false
var rolling := false
var selected := -1

const COLORS := ["ffea29","5eff29","29b4ff","ff2929","d3d1cf"]

static func describe(state:Dictionary,prayers:Array,skills:Dictionary,items:Dictionary,icons:Dictionary={}) -> Dictionary:
	var reader := Core.create()
	if not reader:
		return script_describe(state,prayers,skills,items,icons)
	var actual:Dictionary = reader.describe(state.key,prayers,skills,items,icons)
	if Core.mode=="native":
		return actual
	var expected := script_describe(state,prayers,skills,items,icons)
	Core.compare("blessing",actual,expected)
	return expected

static func script_describe(state:Dictionary,prayers:Array,skills:Dictionary,items:Dictionary,icons:Dictionary={}) -> Dictionary:
	var history := PackedStringArray()
	for id in state.key.split("_",false):
		if id in ["1","2","3","4","5"]:
			var index := int(id)-1
			history.append("<color=#%s>%s</color>"%[COLORS[index],SIGNS[index]])
	var result := {"history":" - ".join(history) if state.key else "Chưa Chúc phúc",
		"word":"","thing":"","buffs":"","awards":[]}
	# Prior packs stored XML rows directly. Resolve duplicate results by last assignment.
	for i in range(prayers.size()-1,-1,-1):
		var record:Dictionary = prayers[i]
		if record.Result!=state.key:
			continue
		result.word = record.PrayWord
		result.thing = record.PrayThing
		var buffs := PackedStringArray()
		for effect in record.Buffs:
			var skill:Dictionary = skills.get(str(int(effect.Key)),{})
			if skill:
				buffs.append("%s (Cấp %d)"%[skill.Name,effect.Value])
		result.buffs = "\n".join(buffs)
		for award in record.Items:
			var id := int(award.Key)
			var item:Dictionary = items.get(str(id),{})
			if item.is_empty():
				continue
			var count := int(award.Value)
			var key:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
			var tile:Array = icons.get(key,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))
			var source := {2:id,9:count,10:1,12:100,13:int(item.get("Series",-1))}
			result.awards.append({"id":id,"count":count,"name":item.Name,"source":source,"icon":tile})
		break
	return result

static func position(angle:int) -> int:
	var degree := absi(angle)%360
	if degree==0 or degree>288:
		return 1
	return 5-int((degree-1)/72.0)

static func destination(slot:int,offset:int) -> int:
	return (slot-1 if slot in [1,2,3,4] else 4)*72+offset

func snapshot() -> Array:
	return [start,target,total,walked,speed,life,snap,rolling,selected,angle()]

func restore(values:Array):
	start = values[0]
	target = values[1]
	total = values[2]
	walked = values[3]
	speed = values[4]
	life = values[5]
	snap = values[6]
	rolling = values[7]
	selected = values[8]

func apply(state:Dictionary,offset:int):
	if not bridge:
		script_apply(state,offset)
		return
	var values:Array = bridge.apply_prayer(state,offset)
	if Core.mode=="native":
		restore(values)
		return
	script_apply(state,offset)
	Core.compare("prayer",values,snapshot())

func script_apply(state:Dictionary,offset:int):
	rolling = false
	selected = -1
	if state.action!=1:
		target = 0
		var ids:PackedStringArray = state.key.split("_")
		if state.key and ids.size()<5:
			selected = int(ids[-1])
			target = destination(selected,offset)
		return
	start = target
	target = destination(state.stop,offset)
	total = state.rounds*360+target-start
	life = 0.0
	walked = 0.0
	speed = 0.0
	snap = false
	rolling = true

func step(delta:float):
	if not rolling:
		return
	if not bridge:
		script_step(delta)
		return
	var values:Array = bridge.advance_prayer(delta)
	if Core.mode=="native":
		restore(values)
		return
	script_step(delta)
	Core.compare("prayer step",values,snapshot())

func script_step(delta:float):
	if snap:
		walked = total
		rolling = false
		return
	life += delta
	var rising := walked<=floori(total/2.0)
	speed += life*(0.01 if rising else -0.01)
	walked += speed*life
	if not rising:
		walked = minf(walked,total)
		if speed<=0:
			snap = walked<total
			rolling = snap
			return
	selected = position(int(fposmod(-start-walked,360.0)))

func angle() -> float:
	return start+walked if rolling else float(target)
