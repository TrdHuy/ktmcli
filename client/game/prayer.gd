extends RefCounted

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

static func describe(state:Dictionary,prayers:Array,skills:Dictionary,items:Dictionary) -> String:
	var history := PackedStringArray()
	for id in state.key.split("_",false):
		if id in ["1","2","3","4","5"]:
			history.append(SIGNS[int(id)-1])
	var lines := PackedStringArray([" - ".join(history) if state.key else "Chưa Chúc phúc"])
	for record in prayers:
		if record.Result!=state.key:
			continue
		lines.append(record.PrayWord)
		lines.append(record.PrayThing)
		for effect in record.Buffs:
			var skill:Dictionary = skills.get(str(effect.Key),{})
			if skill:
				lines.append("%s (Cấp %d)"%[skill.Name,effect.Value])
		for award in record.Items:
			var item:Dictionary = items.get(str(award.Key),{})
			if item:
				lines.append("%s × %d"%[item.Name,award.Value])
		break
	return "\n".join(lines)

static func position(angle:int) -> int:
	var degree := absi(angle)%360
	if degree==0 or degree>288:
		return 1
	return 5-int((degree-1)/72.0)

static func destination(slot:int,offset:int) -> int:
	return (slot-1 if slot in [1,2,3,4] else 4)*72+offset

func apply(state:Dictionary,offset:int):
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
