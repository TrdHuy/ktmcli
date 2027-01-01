# Cường hóa, luyện huyền tinh, chế tạo và các cửa sổ nhập đồ của server.
extends RefCounted

const Desk = preload("desk.gd")
const Bag = preload("bag_items.gd")
const Crafting = preload("crafting.gd")
const Crystals = preload("crystals.gd")
const Submission = preload("submission.gd")

var desk:Desk
var field
var level_up = preload("equip_level_up.gd").new()
var enhance = preload("enhance.gd").new()
var signet = preload("signet.gd").new()
# Tên bảng -> thao tác người chơi, mô hình của bảng đọc ở tick().
var events := {"level_up":[],"enhance":[],"signet":[]}
var crystals = Crystals.new()
var input_windows = preload("input_windows.gd").new()
var submission = Submission.new()
# Bảng nhập đang là ô mã quà.
var gift := false
var crafting = Crafting.new()
var crafting_status := {}
var made := 0                   # số lần chế xong từ lúc vào game
# Cấp nghề và số nguyên liệu mà bảng đang hiện.
var crafting_level := -1
var crafting_held := {}
# Danh sách công thức của nghề đang mở, và mã những công thức làm được ngay.
var crafting_trade := -1
var crafting_rows := []
var crafting_enough := []
var crafting_points := []
var listed := {}
var leaving := false           # đóng bảng khi lần đang chế xong
# TargetType của nhiệm vụ chế tạo, PropsName là món phải chế.
const CRAFT_GOAL := 10

func _init(shared:Desk):
	desk = shared
	field = shared.field

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"level_up_item","enhance_item","signet_item":
			var panel := op.trim_suffix("_item")
			if desk.showing(panel):
				events[panel].append(data)
		"crystals":
			change_stones(data)
		"submission":
			submit(data)
		"production":
			produce(data)
		_:
			return false
	return true

# Rời map thì bỏ mọi cửa sổ nhập đồ đang xếp chồng.
func leave():
	input_windows.clear()
	submission = Submission.new()

func close_windows():
	if not (level_up.opened or enhance.opened or signet.opened):
		return
	for pair in [["level_up",level_up],["enhance",enhance],["signet",signet]]:
		pair[1].clear()
		events[pair[0]].clear()
		desk.close(pair[0])

func take_events(panel:String) -> Array:
	var result:Array = events[panel]
	events[panel] = []
	return result

func windows():
	var session := desk.session
	var enhancing:bool = enhance.opened
	present("level_up",level_up.tick(session,field.items,field.upgrades,take_events("level_up")))
	present("enhance",enhance.tick(session,field.items,field.upgrades,take_events("enhance")))
	present("signet",signet.tick(session,field.items,field.upgrades.levels,take_events("signet")))
	if session.windows or (input_windows.stack and not desk.showing("submission")):
		receive_inputs()
	for window in session.windows:
		if window.name=="UIEnhance":
			enhancing = window.open
		if crystals.accepts_window(window,desk.showing("crystals"),enhancing):
			if window.open:
				crystals = Crystals.new()
				if crystals.configure(window.name,window.args,field.items,field.upgrades.values):
					crystals.sync(session)
					show_crystals(true)
			else:
				desk.close("crystals")
	if desk.showing("crystals"):
		refresh_crystals()

# result là câu trả lời của một mô hình cường hóa: view, close, warning, order.
func present(panel:String,result:Dictionary):
	if result.get("close",false):
		desk.close(panel)
	elif result.has("view"):
		desk.show(panel,{"result":result,"cells":desk.bag_cells()})
	if result.get("dismiss_item",false):
		desk.close("item")
	desk.notice(result.get("warning",""))
	if result.has("order"):
		desk.order("forge",result.order)

func refresh_crystals():
	var session := desk.session
	crystals.money = session.money
	crystals.locked = session.locked
	for result in session.forge_results:
		if result.command==crystals.command():
			crystals.sync(session)
			crystals.complete()
			show_crystals()
	if session.bag_events:
		crystals.sync(session)
		show_crystals()

func show_crystals(opening:=false):
	desk.show("crystals",{"state":crystals.view(field.items,desk.bag_cells(),field.icons),"opening":opening})

func change_stones(data:Dictionary):
	if not field.online or not desk.showing("crystals") or not crystals.current(data,field.local_actor,field.inventory.entries):
		return
	match data.action:
		"combine":
			var request:Dictionary = crystals.order(crystals.money,crystals.locked)
			if request.has("warning"):
				desk.notice(request.warning)
			else:
				desk.order("forge",request)
			return
		"add":
			if crystals.stock.has(data.id):
				desk.notice(crystals.add(crystals.stock[data.id]))
		"remove":
			crystals.remove(data.id)
		"payment":
			crystals.bound = data.bound
	show_crystals()

# Cửa sổ nhập đồ và mã quà

func receive_inputs():
	# Chữ mã quà và chỗ cuộn của cửa sổ bị che là việc của ui, game không giữ.
	var active:Dictionary = input_windows.update(desk.session.windows,desk.session.goods,field.items,desk.showing("submission"),"",0)
	if active:
		submission = active.model
		gift = active.command==input_windows.GIFT
		show_submission(true)

func show_submission(fresh:=false):
	desk.show("submission",{"state":{} if gift else submission.view(field.icons,field.capacity),"fresh":fresh,"gift":gift})

func refresh_submission():
	if desk.showing("submission") and not gift:
		submission.sync(desk.session.goods)
		show_submission()

func submit(data:Dictionary):
	if not field.online or not desk.showing("submission"):
		return
	match data.action:
		"put":
			var warning:String = submission.put(data.id)
			if warning:
				desk.notice(warning)
				return
		"remove":
			submission.remove(data.id)
		"send":
			var order:Dictionary = submission.submit() if not data.gift else (
				{"command":input_windows.GIFT,"code":data.value} if data.value else {"warning":"Hãy nhập GiftCode!"})
			if order.has("warning"):
				desk.notice(order.warning)
				return
			desk.order("submission",order)
			desk.close("submission")
			return
	show_submission()

# Chế tạo

func produce(data:Dictionary):
	var open := desk.showing("crafting")
	if not field.online or open==(data.action=="open"):
		return
	# Đang chế thì giữ nguyên món, đổi món lúc này sẽ không biết món nào vừa xong.
	# Bấm đóng thì làm nốt lần này rồi đóng.
	if crafting.pending and data.action not in ["open","stop"]:
		if data.action=="close":
			crafting.stop()
			leaving = true
		return
	match data.action:
		"open":
			crafting = Crafting.new()
			leaving = false
			crafting.data = field.tables.trades
			crafting.items = field.items
			crafting.quests = field.tasks.definitions
			crafting.wanted = craft_goals()
			crafting.learn(desk.session)
			crafting_status = {}
			if not crafting.seek():
				crafting.arrange()
			show_choices(0)
		"close":
			crafting.stop()
			desk.close("crafting")
		"tab","category":
			crafting.stop()
			crafting.trail = []
			if data.action=="tab":
				crafting.reset(data.id)
				crafting.arrange()
			else:
				crafting.arrange(data.id)
			show_choices(1)
		"select":
			crafting.stop()
			crafting.trail = []
			crafting.inspect(data.id)
			show_choices(2)
		"follow":
			crafting.stop()
			if crafting.follow(data.id):
				show_choices(1)
		"back":
			crafting.stop()
			crafting.back()
			show_choices(1)
		"make":
			if crafting.locked:
				desk.notice(crafting.status().hint)
			else:
				crafting.start(int(data.times))
				send_recipe()
		"stop":
			crafting.stop()

# depth: 0 là mở bảng, 1 là đổi nghề hoặc sang công thức khác nghề, 2 là chỉ đổi món đang chọn.
func show_choices(depth:int):
	var choices:Dictionary = crafting.choices()
	if depth<2 or crafting_trade!=crafting.category:
		crafting_trade = crafting.category
		crafting_rows = []
		for recipe in crafting.rows_of(crafting.category):
			var card := listing(recipe)
			if card:
				crafting_rows.append(card)
		crafting_enough = []
	choices.rows = crafting_rows
	crafting_level = crafting.trade_level(crafting.category)
	desk.show("crafting",{"choices":choices,"depth":depth})
	show_parts()
	show_enough()

# Hình, tên và màu của một món không đổi trong lúc chơi nên chỉ tính một lần.
func listing(recipe:Dictionary) -> Dictionary:
	var card:Dictionary = crafting.listing(recipe)
	if not card:
		return card
	var id := int(card.source[2])
	if not listed.has(id):
		var look:Dictionary = field.describe_item(card.source,1)
		listed[id] = {"name":field.rating.label(field.items[str(id)],0,false).strip_edges(),"icon":look.icon,"color":look.color}
	card.merge(listed[id],true)
	return card

func show_parts():
	var parts:Dictionary = crafting.components()
	describe(parts.products)
	describe(parts.materials)
	crafting_held = crafting.held
	desk.view("crafting_parts",{"parts":parts})

func show_enough():
	var now:Array = crafting.enough()
	if now!=crafting_enough or not now:
		crafting_enough = now
		desk.view("crafting_enough",{"recipes":now})

# Món mà các nhiệm vụ đang làm cần chế, nhiệm vụ chính trước.
func craft_goals() -> Array:
	var main := []
	var side := []
	for task in field.tasks.active:
		var row:Dictionary = field.tasks.definitions.get(str(int(task[2])),{})
		if row and int(row.get("TargetType",-1))==CRAFT_GOAL and not field.tasks.ready(task):
			for code in str(row.get("PropsName","")).split(",",false):
				if code.strip_edges().is_valid_int():
					(main if int(row.get("TaskClass",-1))==0 else side).append(int(code))
	return main+side

func describe(rows:Array):
	if not rows:
		return
	var cells := {"slots":{}}
	for card in rows:
		cells.slots[cells.slots.size()] = card
		card.merge(field.describe_item(card.source,card.count),true)
		card.name = field.rating.label(field.items[str(card.id)],0,false)
	Bag.decorate(cells,field.items,desk.item_context())

# Những gì phần hướng dẫn cần biết về bảng chế tạo: món đang chọn, số lần đã chế, nguyên liệu của món đó.
func bench() -> Dictionary:
	var products:Array = crafting.recipe.get("ListProduceOut",[]) if crafting.selected or crafting.locked else []
	var open := desk.showing("crafting")
	return {"product":int(products[0].ItemTemplateID) if products and open else 0,"made":made,"needs":crafting.needs(),
		"gene":crafting.gene if open else -1,"trade":crafting.category if open else 0,"running":open and crafting.duration>=0}

func send_recipe():
	crafting.full = field.full()
	# Biết trước server sẽ từ chối thì không gửi.
	if crafting.ready and (crafting.full or not crafting.status().sufficient):
		crafting.stop()
		crafting.done = -1                                     # dừng giữa chừng thì phải nói vì sao
		var blocked:Array = crafting.status().warnings
		if blocked:
			desk.notice(blocked[0])
		return
	var order:Dictionary = crafting.request()
	if order.has("warning"):
		crafting.stop()
		desk.notice(order.warning)
	elif order:
		order.profession = int(crafting.recipe.get("Belong",0))
		desk.order("craft",order)

func craft(delta:float):
	if not desk.showing("crafting") or not desk.playing():
		return
	# Trả lời bắt đầu của server đưa thanh tiến độ về 0 trong một khung.
	crafting.advance(delta)
	crafting.full = field.full()
	crafting.observe(desk.session)
	made += desk.session.production.count(50059)
	if leaving and not crafting.pending:
		leaving = false
		desk.close("crafting")
		return
	for result in crafting.delivery.take():
		var cards:Array = result["items"].keys().map(func(id): return crafting.preview(id,result["items"][id]))
		describe(cards)
		desk.view("crafting_result",{"items":cards,"turn":result.turn})
	# Nghề vừa lên cấp thì công thức mới mở khóa; chế xong, mua hay bán thì số nguyên liệu đổi.
	if crafting_level!=crafting.trade_level(crafting.category):
		if crafting.locked:
			crafting.inspect(int(crafting.recipe.ID))
		show_choices(1)
	elif crafting_held!=crafting.held:
		show_parts()
	if desk.session.bag_events or crafting_points!=crafting.energy:
		crafting_points = crafting.energy.duplicate()
		show_enough()
	if crafting.automatic and crafting.ready and not desk.watching:
		send_recipe()
	var status:Dictionary = crafting.status()
	if crafting_status!=status:
		crafting_status = status.duplicate()
		desk.view("crafting_status",{"status":status})
