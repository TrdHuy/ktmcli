# Hướng dẫn người chơi mới: gom những gì module tutorial cần thấy, nhận nút của khung lời dẫn, xin lưu tiến độ.
extends RefCounted

const Desk = preload("desk.gd")
const Tutorial = preload("tutorial/module.gd")
const Equipment = preload("equipment.gd")
const Bag = preload("bag_items.gd")
const Data = preload("../../libs/gamedata/src/module.gd")
const CELL := 20.0
const HORSE := 10
# Nhiệm vụ gặp người: người cần gặp cũng là người trả, nên nhận xong là trả được, thẻ nhiệm vụ cũng hiện 1/1 ngay.
const MEET := 0
# Còn trong một lượt chơi: chuyển map hay mất mạng thì không đọc lại tiến độ.
const SESSION := ["playing","entering","loading_region","disconnected","reconnecting"]

var desk:Desk
var field
var tutorial := Tutorial.make()
var sight := Tutorial.Sight.new()
var scripted := false           # gói có kịch bản
var role := -1                  # nhân vật đang được hướng dẫn, -1 khi chưa có tiến độ
var cue:Data.Cue = null
# Điểm tiềm năng server báo gần nhất; infra hỏi khi vào game và mỗi lần lên cấp.
var spare := 0
# Túi đếm lại khi đổi món, cấp, phái hoặc bộ đồ.
var bag_seen := []
var needs := {}                 # nguyên liệu của món xem gần nhất trong Kỹ Năng Sống -> số cần có
var given := -1                 # nhiệm vụ chính server vừa đưa ra mà bảng của client không ngờ tới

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
		"guide_start":
			if not scripted or not tutorial.start(data.name):
				desk.notice("Gói nội dung chưa có phần hướng dẫn này.")
		_:
			return false
	return true

func off() -> bool:
	return not scripted or role<0 or tutorial.skipped()

# ready: cảnh đã mở và không có bảng hồi sinh. Gọi cuối step(), khi mọi phần đã xong việc của khung.
func advance(delta:float,ready:bool,bench:Dictionary):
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
	sight.product = bench.product
	sight.crafted = bench.made
	sight.craft_gene = bench.gene
	sight.craft_trade = bench.trade
	sight.crafting = bench.running
	needs = bench.needs
	mark()
	cue = tutorial.step(sight)
	var progress := tutorial.take_progress()
	if progress:
		desk.order("save_guide",progress)

func look(delta:float,ready:bool):
	var session := desk.session
	var level := int(session.vitals.get("level",0))
	sight.elapsed = delta
	sight.ready = ready and field.alive
	# Trong chuỗi tân thủ thì chặng thay cho nhiệm vụ chính, nhiệm vụ cũ không được chỉ vào.
	var dojo:Data.Dojo = session.get("dojo")
	sight.dojo = dojo.stage if dojo else 0
	sight.quest = {} if sight.dojo else quest(level)
	sight.completed = field.tasks.completed
	sight.level = level
	sight.joined = session.faction>0 and sight.dojo==0
	for row in session.profiles:
		if row.get(1) is Dictionary:
			spare = int(row[1].get(1,0))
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
			var kind := int(definition.TargetType)
			return {"id":int(row[2]),"type":kind,"state":"ready" if kind==MEET or tasks.ready(row) else "taken"}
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

# Đánh dấu cho ui biết chỗ nào thuộc nhiệm vụ chính: thẻ trong bảng nhiệm vụ, dòng trong hội thoại, món cần dùng, cần mua hoặc mặc được.
# Bảng của khung này đã nằm hết trong hàng đợi, vì thao tác nào cũng chạy trong step().
func mark():
	var id:int = sight.quest.get("id",-1)
	for row in field.tracked:
		if int(row.id)==id:
			row.main = true
	for view in desk.views:
		match view.panel:
			"dialogue":
				answer(view.data.state,id)
			"bag":
				var goods := props(id,4)
				for cell in view.data.cells.slots.values():
					var item := int(cell.source[2])
					cell.goal = goods.has(item)
					cell.wearable = sight.wearable and cell.equip and not cell.blocked and vacant(item)
			"shop":
				var wanted := props(id,3)
				wanted.merge(stuff(id))
				if not wanted:
					wanted = needs
				for offer in view.data.state.offers:
					var item := int(offer.get("source",{}).get(2,-1))
					offer.goal = maxi(0,wanted.get(item,0)-sight.items.get(item,0))

# Dòng nhận, làm tiếp hoặc trả nhiệm vụ mang mã nhiệm vụ. "Để sau" cũng dùng mã đó nhưng không có tên nhiệm vụ.
func answer(state:Dictionary,id:int):
	var title:String = field.tasks.definitions.get(str(id),{}).get("Title","")
	for key in state.get("choices",{}):
		if int(key)==id and title and (sight.quest.state=="offered" or title in state.choices[key]) or int(key)==given and sight.quest.state=="offered":
			state.quest = key
			return
	# Server có thể giao nhiệm vụ khác với bảng của client (bảng còn 126, server đi thẳng 125 -> 127): lấy đúng dòng server đưa ra.
	for key in state.get("choices",{}):
		var row:Dictionary = field.tasks.definitions.get(str(int(key)),{})
		if row and int(row.get("TaskClass",-1))==0 and str(row.get("Title","")).strip_edges() and str(row.Title).strip_edges() in state.choices[key]:
			state.quest = key
			given = int(key)                                       # bảng "Tiếp nhận" hiện sau đó chỉ có mã, không có tên
			return

# Món mà nhiệm vụ chính bắt dùng (4), mua (3) hoặc chế tạo (10) -> số lượng.
func props(id:int,kind:int) -> Dictionary:
	var row:Dictionary = field.tasks.definitions.get(str(id),{})
	var result := {}
	if sight.quest.get("type")==kind and sight.quest.state=="taken":
		for code in str(row.get("PropsName","")).split(",",false):
			if code.strip_edges().is_valid_int():
				result[int(code)] = int(row.TargetNum)
	return result

# Nguyên liệu của món mà nhiệm vụ chính bắt chế tạo (10) -> số lượng. Món đã có trong túi thì thôi.
func stuff(id:int) -> Dictionary:
	var result := {}
	var made := props(id,10)
	for product in made:
		if sight.items.get(product,0)>=made[product]:
			continue
		for recipe in field.tables.get("trades",{}).get("TotalRecipe",[]):
			if recipe.ListProduceOut.any(func(row): return int(row.ItemTemplateID)==product):
				for row in recipe.ListStuffRequest:
					result[int(row.ItemTemplateID)] = int(row.Number)*made[product]
				break
	return result

func vacant(id:int) -> bool:
	var place := Equipment.slot(int(field.items.get(str(id),{}).get("DetailType",-1)))
	return place>=0 and not field.inventory.worn.has(place)
