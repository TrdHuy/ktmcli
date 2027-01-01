# Túi đồ, chi tiết món, ví, kho và mua bán.
extends RefCounted

const Desk = preload("desk.gd")
const Load = preload("contract/load.gd")
const Shop = preload("shop.gd")
const Wallet = preload("wallet.gd")
const Exchange = preload("exchange.gd")
const Stall = preload("stall_items.gd")
const Warehouse = preload("warehouse.gd")

var desk:Desk
var field
var funds := []
# Bảng đang mở, để cập nhật giá và số mua được khi ví hoặc túi đổi.
var shop := {}
var catalog := {}
var store := {}

func _init(shared:Desk):
	desk = shared
	field = shared.field

func handle(op:String,data:Dictionary) -> bool:
	match op:
		"open_bag":
			if field.online:
				field.pause()
				desk.show("bag",{"cells":desk.bag_cells()})
		"inspect_item":
			inspect(data)
		"use_items","bag_modify":
			if data.get("action","") in ["unequip","split"] or (field.alive and field.conditions.action_allowed()):
				desk.order(op,data)
		_:
			return false
	return true

# Chỉ số ngẫu nhiên của món nằm trong chuỗi server gửi, infra giải rồi trả ngay trong khung.
func inspect(data:Dictionary):
	var context := desk.item_context()
	context.spells = field.spells.data if field.spells else {}
	context.reputation = field.tables.get("reputation",[])
	context.mantles = field.tables.get("mantles",[])
	context.owned = field.inventory.entries
	var worn:Dictionary = field.inventory.worn
	var comparison:Dictionary = field.rating.comparison(data.row,worn,field.items,context)
	# Đang xem bot thì chi tiết món không có giá và nút thao tác.
	desk.ask(Load.Kind.ROLLS,{"rows":[data.row,comparison],"context":context,"worn":worn,
		"shop":{} if desk.watching else data.get("shop",{}),"actions":[] if desk.watching else data.get("actions",[])})

func rolls_ready(request:Dictionary,rolls:Dictionary):
	request.context.generated = rolls
	var card:Dictionary = field.rating.details(request.rows[0],request.worn,field.items,field.symbols,request.context,
		request.shop,request.actions)
	if card:
		desk.show("item",{"card":card})

func money():
	var session := desk.session
	if funds!=session.funds:
		funds = session.funds.duplicate()
		desk.view("wallet",{"labels":Wallet.labels(funds)})
		if shop and desk.showing("shop"):
			# open false là chỉ đổi số mua được: món đang chọn và số lượng trên bảng giữ nguyên.
			Shop.update_funds(shop.offers,funds)
			desk.view("shop",{"state":shop.merged({"open":false},true)})
	if session.rewards:
		for row in Wallet.messages(session.rewards):
			desk.view("gain",{"row":row})

func hints():
	for event in desk.session.item_hints:
		if field.items.has(str(event.item)):
			desk.view("reward",{"item":field.describe_item(event.row,event.amount)})

# Túi đồ đổi. Trả true khi có thay đổi, để các bảng khác dùng túi đồ cập nhật theo.
func receive() -> bool:
	var session := desk.session
	if session.bag_events.is_empty():
		return false
	var changes:Dictionary = field.refresh_bag(session.goods,session.bag_events)
	if desk.playing() and changes.stop:
		desk.move(changes.stop)
	for text in changes.messages:
		desk.notice(text)
	if desk.showing("bag"):
		desk.view("bag",{"cells":desk.bag_cells()})
	if desk.showing("trade"):
		desk.view("trade_stock",{"cells":Exchange.inventory(field,desk.item_context())})
	if desk.showing("stall"):
		var stock:Array = Shop.stock(session.goods,field.items,false)
		desk.view("stall_stock",{"rows":Stall.decorate(stock,field.items,field.icons,field.rating)})
	return true

# Kho gửi lại cả hai lưới khi server mở, khi kho hoặc túi đổi; ngoài ra chỉ khi số bạc hay quyền chuyển đồ đổi.
func warehouse():
	var session := desk.session
	if not desk.playing() or not (session.warehouse.open or desk.showing("warehouse")):
		store = {}
		return
	var state := Warehouse.screen(field,session,desk.item_context())
	if state.has("store") or state!=store:
		if session.warehouse.open:
			desk.show("warehouse",{"state":state})
		else:
			desk.view("warehouse",{"state":state})
	store = state.duplicate()
	store.erase("bag")
	store.erase("store")

func trade():
	if desk.session.trade:
		var state := Exchange.screen(field,desk.session,desk.item_context())
		if state.open:
			desk.show("trade",{"state":state})
		else:
			desk.view("trade",{"state":state})

func stall():
	var session := desk.session
	if session.stall:
		desk.show("stall",{"state":Shop.stall(session.stall,session.goods,field.items,field.icons,field.rating),"limit":field.capacity})

func shops():
	var session := desk.session
	if session.tokens and not desk.showing("tokens"):
		catalog = Shop.catalog(session.tokens,field.items,session.funds,session.goods,field.icons)
		desk.show("tokens",{"catalog":catalog})
	elif catalog and desk.showing("tokens"):
		var moved:bool = catalog.funds!=session.funds
		if moved:
			Shop.balance(catalog,session.funds)
		if session.bag_events:
			Shop.replace_coupons(catalog,session.goods,field.items,field.icons)
		if moved or session.bag_events:
			desk.view("tokens",{"catalog":catalog})
	if session.shop or (desk.showing("shop") and session.bag_events):
		desk.view("shop_stock",{"cells":Shop.counter(field,session,desk.item_context())})
	if session.shop:
		var state:Dictionary = Shop.view(session.shop,field.items,session.funds)
		if state.open:
			shop = state
			desk.show("shop",{"state":state})
		else:
			desk.view("shop",{"state":state})
			keep_limits(state.offers)
	elif shop and session.bag_events and desk.showing("shop"):
		# Túi đổi sau trả lời của tiệm, và món bán giá 0 thì tiền cũng không đổi: báo lại để dấu "món cần mua" tính theo túi mới.
		desk.view("shop",{"state":shop.merged({"open":false},true)})

# Trả lời bán và mua lại chỉ đổi số mua được của bảng đang mở.
func keep_limits(offers:Array):
	var current:Array = shop.get("offers",[])
	for i in mini(current.size(),offers.size()):
		if current[i].id==offers[i].id:
			current[i].maximum = offers[i].maximum
