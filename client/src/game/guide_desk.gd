# Hướng dẫn người chơi mới: gom những gì module tutorial cần thấy, nhận nút của khung lời dẫn, xin lưu tiến độ.
extends RefCounted

const Desk = preload("desk.gd")
const Tutorial = preload("tutorial/module.gd")
const Equipment = preload("equipment.gd")
const Bag = preload("bag_items.gd")
const Data = preload("../../libs/gamedata/src/module.gd")
const CELL := 20.0
const HORSE := 10
# Còn trong một lượt chơi: chuyển map hay mất mạng thì không đọc lại tiến độ.
const SESSION := ["playing","entering","loading_region","disconnected","reconnecting"]

var desk:Desk
var field
var tutorial := Tutorial.make()
var sight := Tutorial.Sight.new()
var scripted := false           # gói có kịch bản
var role := -1                  # nhân vật đang được hướng dẫn, -1 khi chưa có tiến độ
var cue:Data.Cue = null
# Điểm tiềm năng server báo gần nhất. Chưa nhận bảng thuộc tính nào thì là 0.
var spare := 0
# Túi đếm lại khi đổi món, cấp, phái hoặc bộ đồ.
var bag_seen := []

func _init(shared:Desk):
	desk = shared
	field = shared.field

func open(scenario:Dictionary):
	scripted = not scenario.is_empty()
	tutorial.open(scenario)

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"guide_next":
			tutorial.next(data.id)
		"guide_skip":
			tutorial.skip()
		"guide_restart":
			tutorial.restart()
		_:
			return false
	return true

func off() -> bool:
	return not scripted or role<0 or tutorial.skipped()

# ready: cảnh đã mở. Gọi cuối step(), khi mọi phần đã xong việc của khung.
func advance(delta:float,ready:bool):
	cue = null
	var session := desk.session
	if role>=0 and (session.phase not in SESSION or session.role!=role):
		tutorial.close()
		role = -1
		spare = 0
	if desk.watching or not scripted:
		return
	if role<0 and desk.playing() and session.guide_progress!=null:
		role = session.role
		tutorial.resume(session.guide_progress)
	if role<0:
		return
	look(delta,ready)
	cue = tutorial.step(sight)
	var progress := tutorial.take_progress()
	if progress:
		desk.order("save_guide",progress)

func look(delta:float,ready:bool):
	var session := desk.session
	var level := int(session.vitals.get("level",0))
	sight.elapsed = delta
	sight.ready = ready and field.alive and session.revival.is_empty()
	sight.quest = quest(level)
	sight.completed = field.tasks.completed
	sight.level = level
	sight.joined = session.faction>0
	for row in session.profiles:
		if row is Array and row.size()>1:
			spare = int(row[1][1])
	sight.points = spare
	sight.skill_points = session.points
	bag()
	sight.mount = field.inventory.worn.has(HORSE)
	sight.riding = field.riding
	sight.map_id = field.map_id
	sight.cell = Vector2i((field.hero/CELL).floor())
	sight.pathing = field.finding_path()
	sight.auto = field.combat_indicator()!=0
	sight.fighting = sight.auto or field.striking or field.casting.chasing>=0
	sight.panels = desk.surface.panels
	sight.touched = desk.surface.touched

# Nhiệm vụ chính đang làm; không có thì nhiệm vụ kế tiếp nếu đủ cấp để nhận.
func quest(level:int) -> Dictionary:
	var tasks = field.tasks
	for row in tasks.active:
		var definition:Dictionary = tasks.definitions.get(str(int(row[2])),{})
		if definition and int(definition.get("TaskClass",-1))==0:
			return {"id":int(row[2]),"type":int(definition.TargetType),"state":"ready" if tasks.ready(row) else "taken"}
	var next:Dictionary = tasks.next(0)
	if next.is_empty() or level<int(next.get("MinLevel",0)) or level>int(next.get("MaxLevel",0)):
		return {}
	return {"id":int(next.ID),"type":int(next.TargetType),"state":"offered"}

func bag():
	var context := desk.item_context()
	var seen := [field.inventory.slots,sight.level,context.faction,context.route,context.reserve]
	if bag_seen and is_same(bag_seen[0],seen[0]) and bag_seen.slice(1)==seen.slice(1):
		return
	bag_seen = seen
	sight.items = {}
	sight.wearable = false
	for row in field.inventory.slots.values():
		var id := int(row[2])
		sight.items[id] = sight.items.get(id,0)+int(row[9])
		var item:Dictionary = field.items.get(str(id),{})
		if sight.wearable or not item.get("IsEquip",false) or not Bag.eligible(item,context):
			continue
		var place := Equipment.slot(int(item.DetailType))
		sight.wearable = place>=0 and not field.inventory.worn.has(place)
