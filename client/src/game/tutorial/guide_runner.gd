# Chọn bước theo kịch bản. Luật chọn ghi ở contract/scenario.gd.
extends "contract/tutorial.gd"

const Rules = preload("rules.gd")

var guides := []
var speakers := {}
var rules := Rules.new()
var active := false
var off := false
var seen := {}
# Máy chưa có tiến độ và chưa đủ dữ liệu để biết đây là người mới hay nhân vật cũ.
var undecided := false
var dirty := false
var current := {}               # bước đang hiện
var stop := []                  # điều kiện dừng của guide chứa bước đó
var cue:Data.Cue = null
var running := ""               # lượt người chơi tự gọi bằng start(), rỗng khi không có
const PATIENCE := 10.0          # giây không có bước nào hợp thì coi như người chơi đã bỏ ngang lượt
var lull := 0.0
var turn := []                  # các bước còn lại của lượt đó

func open(scenario: Dictionary) -> void:
	guides = []
	speakers = {}
	halt()
	if scenario.is_empty():
		return
	if scenario.get("schema")!=Scenario.SCHEMA or not scenario.get("guides") is Array or not scenario.get("speakers") is Dictionary:
		push_warning("Kịch bản hướng dẫn sai phiên bản hoặc hỏng, bỏ cả file")
		return
	speakers = scenario.speakers
	for guide in scenario.guides:
		if not guide is Dictionary or not guide.has_all(Scenario.GUIDE) or not Rules.valid(guide.stop,false) or not guide.steps is Array:
			push_warning("Bỏ một phần hướng dẫn sai: %s"%(guide.get("id","?") if guide is Dictionary else "?"))
			continue
		var steps := []
		for step in guide.steps:
			if usable(step):
				steps.append(step)
			else:
				push_warning("Bỏ bước hướng dẫn client không hiểu: %s"%(step.get("id","?") if step is Dictionary else "?"))
		guides.append({"newcomer":guide.newcomer,"stop":guide.stop,"steps":steps})

func usable(step) -> bool:
	return step is Dictionary and step.has_all(Scenario.STEP) and Rules.valid(step.when,false) and Rules.valid(step.done,true) \
		and step.targets is Array

func resume(progress: Dictionary) -> void:
	halt()
	rules.reset()
	var saved = progress.get("seen",{})
	seen = saved.duplicate() if saved is Dictionary else {}
	off = progress.get("skipped",false)==true
	undecided = progress.is_empty() and guides.any(func(guide): return guide.newcomer)
	dirty = false
	active = true

func close() -> void:
	active = false
	dirty = false
	halt()

func halt() -> void:
	running = ""
	turn = []
	drop()

func drop() -> void:
	current = {}
	stop = []
	cue = null

func step(sight: Sight) -> Data.Cue:
	if not active or guides.is_empty() or not sight.ready:
		return null
	rules.observe(sight)
	if undecided:
		decide(sight)
	if (off or undecided) and not running:
		return null
	if current:
		if rules.any(current.done,sight):
			finish()
		elif rules.any(stop,sight) or not rules.all(current.when if not running else current.when.filter(func(rule): return rule["is"]!="started"),sight):
			drop()
	if current.is_empty():
		pick(sight)
	if running:
		lull = 0.0 if current else lull+sight.elapsed
		if lull>=PATIENCE:
			halt()
	if cue:
		cue.dim = current.dim==true and not sight.fighting
	return cue

# Nhân vật cũ đã qua hết phần cho người mới thì coi như đã bỏ qua. Chưa thấy nhiệm vụ hay chặng tân thủ nào thì chờ, vì có thể server chưa gửi.
func decide(sight:Sight) -> void:
	off = guides.all(func(guide): return not guide.newcomer or rules.any(guide.stop,sight))
	if off or sight.quest or sight.dojo:
		undecided = false
		dirty = true

func pick(sight:Sight) -> void:
	for row in turn:
		if rules.all(row.when.filter(func(rule): return rule["is"]!="started"),sight):
			show(row,[],sight)
			return
	if running:
		return
	for guide in guides:
		if rules.any(guide.stop,sight):
			continue
		for row in guide.steps:
			# Trong chuỗi tân thủ chỉ bước viết riêng cho chặng được chỉ vào (KiemTheMobile#517).
			if sight.dojo and not row.when.any(func(rule): return rule["is"]=="dojo"):
				continue
			if (row.times<=0 or seen.get(row.id,0)<row.times) and rules.all(row.when,sight):
				show(row,guide.stop,sight)
				return

func show(row:Dictionary,ending:Array,sight:Sight) -> void:
	current = row
	stop = ending
	rules.walked = 0
	rules.made = sight.crafted
	cue = describe(row)

func describe(row:Dictionary) -> Data.Cue:
	var who:Dictionary = speakers.get(row.speaker,{})
	var result := Data.Cue.new()
	result.id = row.id
	result.speaker = who.get("name","")
	result.portrait = who.get("portrait","")
	result.text = row.text
	result.targets = row.targets
	result.gesture = row.gesture
	result.called = running!=""
	result.next = row.done.any(func(rule): return rule["is"]=="read")
	return result

func finish() -> void:
	if running:
		turn = turn.slice(turn.find(current)+1)
		if turn.is_empty():
			halt()
		drop()
		return
	# Bước nhắc mãi thì không cần nhớ số lần, đỡ ghi máy mỗi lần nhắc.
	if current.times>0:
		seen[current.id] = int(seen.get(current.id,0))+1
		dirty = true
	drop()

func next(id: String) -> void:
	if cue and cue.id==id and cue.next:
		finish()

func start(name: String) -> bool:
	var steps := []
	for guide in guides:
		steps += guide.steps.filter(func(row): return Rules.starter(row)==name)
	if not active or steps.is_empty():
		return false
	halt()
	running = name
	lull = 0.0
	turn = steps
	return true

func skip() -> void:
	if running:
		halt()
		return
	off = true
	undecided = false
	dirty = true
	drop()

func restart() -> void:
	off = false
	undecided = false
	seen = {}
	dirty = true
	halt()

func skipped() -> bool:
	return off

func take_progress() -> Dictionary:
	if not dirty:
		return {}
	dirty = false
	return {"skipped":off,"seen":seen.duplicate()}
