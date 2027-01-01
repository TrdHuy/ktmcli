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
	var depth := -1
	match data.action:
		"open":
			crafting = Crafting.new()
			crafting.data = field.tables.trades
			crafting.items = field.items
			crafting.quests = field.tasks.definitions
			crafting.wanted = craft_goals()
			crafting.learn(desk.session)
			crafting_status = {}
			if not crafting.seek():
				crafting.arrange()
			depth = 0
		"close":
			if not crafting.pending:
				desk.close("crafting")
		"tab":
			crafting.reset(data.id)
			crafting.arrange()
			depth = 0
		"category":
			crafting.arrange(data.id)
			depth = 1
		"kind":
			crafting.arrange(crafting.category,data.id)
			depth = 2
		"level":
			crafting.arrange(crafting.category,crafting.kind,data.id)
			depth = 3
		"select":
			crafting.note = ""
			crafting.done = -1
			crafting.select(data.id)
			show_parts()
		"once":
			send_recipe()
		"all":
			crafting.automatic = true
		"stop":
			crafting.automatic = false
	# Chọn món khác thì dừng "Chế tất cả", không để nó chế sang món vừa chọn.
	if data.action in ["tab","category","kind","level","select"]:
		crafting.automatic = false
	if depth>=0:
		show_choices(depth)

func show_choices(depth:int):
	var choices:Dictionary = crafting.choices()
	describe(choices.cards)
	crafting_level = crafting.trade_level(crafting.category)
	desk.show("crafting",{"choices":choices,"depth":depth})
	if crafting.selected:
		show_parts()

func show_parts():
	var parts:Dictionary = crafting.components()
	describe(parts.products)
	describe(parts.materials)
	crafting_held = crafting.held
	desk.view("crafting_parts",{"parts":parts})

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
	var products:Array = crafting.recipe.get("ListProduceOut",[]) if crafting.selected else []
	return {"product":int(products[0].ItemTemplateID) if products and desk.showing("crafting") else 0,"made":made,"needs":crafting.needs()}

func send_recipe():
	crafting.full = field.full()
	# Biết trước server sẽ từ chối thì không gửi.
	if crafting.ready and (crafting.full or not crafting.status().sufficient):
		crafting.automatic = false
		crafting.done = -1                                     # dừng giữa chừng thì phải nói vì sao
		desk.notice(crafting.status().hint)
		return
	var order:Dictionary = crafting.request()
	if order.has("warning"):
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
	# Nghề vừa lên cấp có thể mở bậc mới; chế xong, mua hay bán thì số nguyên liệu đổi.
	if crafting_level!=crafting.trade_level(crafting.category):
		if not crafting.selected and not crafting.note:
			crafting.arrange(crafting.category,crafting.kind)
		show_choices(2)
	elif crafting_held!=crafting.held:
		show_parts()
	if crafting.automatic and crafting.ready and not desk.watching:
		send_recipe()
	var status:Dictionary = crafting.status()
	if crafting_status!=status:
		crafting_status = status.duplicate()
		desk.view("crafting_status",{"status":status})
