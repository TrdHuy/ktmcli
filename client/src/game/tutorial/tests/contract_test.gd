extends RefCounted

const Tutorial = preload("../module.gd")
const Data = preload("../../../../libs/gamedata/src/module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Bản nhỏ nhất: chỉ hiểu quest_any, panel và read, đủ để thử cách gọi.
class FakeTutorial extends Tutorial.Tutorial:
	var steps := []
	var seen := {}
	var off := false
	var active := false
	var dirty := false
	var cue:Data.Cue
	func open(scenario: Dictionary) -> void:
		steps = scenario.guides[0].steps if scenario.get("schema")==Tutorial.Scenario.SCHEMA else []
	func resume(progress: Dictionary) -> void:
		seen = progress.get("seen",{}).duplicate()
		off = progress.get("skipped",false)
		active = true
	func close() -> void:
		active = false
		cue = null
	func holds(rule:Dictionary,sight:Tutorial.Sight) -> bool:
		var ok:bool = {"quest_any":not sight.quest.is_empty(),"panel":sight.panels.has(rule.get("name","")),"read":false}[rule["is"]]
		return ok!=rule.get("not",false)
	func step(sight: Tutorial.Sight) -> Data.Cue:
		if not active or off or not sight.ready:
			return null
		for row in steps:
			if row.times>0 and seen.get(row.id,0)>=row.times or not row.when.all(func(rule): return holds(rule,sight)):
				continue
			if cue==null or cue.id!=row.id:
				cue = Data.Cue.new()
				cue.id = row.id
				cue.text = row.text
				cue.targets = row.targets
				cue.next = row.done.any(func(rule): return rule["is"]=="read")
			elif row.done.any(func(rule): return holds(rule,sight)):
				finish()
				return null
			return cue
		cue = null
		return null
	func finish() -> void:
		seen[cue.id] = seen.get(cue.id,0)+1
		cue = null
		dirty = true
	func next(id: String) -> void:
		if cue and cue.id==id and cue.next:
			finish()
	func start(name: String) -> bool:
		return steps.any(func(row): return row.when.any(func(rule): return rule["is"]=="started" and rule.name==name))
	func skip() -> void:
		off = true
		cue = null
		dirty = true
	func restart() -> void:
		off = false
		seen = {}
		dirty = true
	func skipped() -> bool: return off
	func take_progress() -> Dictionary:
		if not dirty:
			return {}
		dirty = false
		return {"skipped":off,"seen":seen.duplicate()}

func run():
	var quest := {"id":"mo-nhiem-vu","when":[{"is":"quest_any"},{"is":"panel","name":"dialogue","not":true}],
		"done":[{"is":"panel","name":"dialogue"}],"times":1,"speaker":"","text":"Bấm vào nhiệm vụ.","targets":["quest.main"],"gesture":"tap","dim":true}
	var greet := quest.merged({"id":"chao","done":[{"is":"read"}],"targets":[]},true)
	var scenario := {"schema":Tutorial.Scenario.SCHEMA,"speakers":{},"guides":[{"id":"tan-thu","newcomer":true,"stop":[],"steps":[greet,quest]}]}
	for step in [greet,quest]:
		check(step.has_all(Tutorial.Scenario.STEP) and step.size()==Tutorial.Scenario.STEP.size(),"bước mẫu phải đúng các trường của STEP")
		for rule in step.when+step.done:
			check(Tutorial.Scenario.CONDITIONS.has(rule["is"]) and rule.has_all(Tutorial.Scenario.CONDITIONS[rule["is"]]),"điều kiện %s sai trường"%rule["is"])
	check(scenario.guides[0].has_all(Tutorial.Scenario.GUIDE),"guide mẫu thiếu trường")

	var tutorial := FakeTutorial.new()
	tutorial.open(scenario)
	var sight := Tutorial.Sight.new()
	sight.ready = true
	sight.quest = {"id":100,"type":0,"state":"ready"}
	check(sight.quest.state in Tutorial.Scenario.QUEST_STATES,"trạng thái nhiệm vụ mẫu phải nằm trong QUEST_STATES")
	check(tutorial.step(sight)==null,"chưa resume thì không chỉ gì")
	tutorial.resume({})
	var cue := tutorial.step(sight)
	check(cue.id=="chao" and cue.next and cue==tutorial.step(sight),"cùng một bước thì trả cùng một đối tượng")
	tutorial.next("khac")
	check(tutorial.step(sight)==cue,"nút Tiếp của bước đã qua thì bỏ")
	tutorial.next("chao")
	cue = tutorial.step(sight)
	check(cue.id=="mo-nhiem-vu" and tutorial.take_progress()=={"skipped":false,"seen":{"chao":1}},"xong bước thì sang bước sau và có tiến độ để lưu")
	check(tutorial.take_progress().is_empty(),"lấy rồi mà không đổi thì rỗng")
	sight.ready = false
	check(tutorial.step(sight)==null,"đang chuyển bản đồ hoặc đã chết thì không chỉ")
	sight.ready = true
	tutorial.step(sight)
	tutorial.skip()
	check(tutorial.step(sight)==null and tutorial.skipped() and tutorial.take_progress().skipped,"bỏ qua thì im và phải lưu")
	tutorial.restart()
	check(tutorial.step(sight).id=="chao" and not tutorial.skipped(),"bật lại thì chỉ lại từ đầu")
	check(not tutorial.start("crafting"),"kịch bản không có lượt này thì trả false")
	tutorial.close()
	check(tutorial.step(sight)==null,"rời game thì thôi")
	return problems
