extends RefCounted

const Commerce = preload("res://game/commerce.gd")

const Inventory = preload("res://game/inventory.gd")
const Coordinates = preload("res://game/world/coordinates.gd")

const Format = preload("res://game/tasks.gd")
const Dates = preload("res://game/math/values.gd")

static func offer(tab:Dictionary,row:Dictionary,item:Dictionary,funds:Array,duration_ms:int=0) -> Dictionary:
	var currency:int = tab[4]
	var old:int = item.get("Price",0)
	var price:int = old
	if currency in [2,3]:
		price = row[12]
	elif tab[5]>0:
		price = int(old*tab[5]/100.0)
	var output := {"source":{2:row[2]},"shop":{"currency":currency,"listing":row},"id":row[1],"name":item.get("Name",""),"price":price,"original":old,
		"limit":row[13],"remaining":row[14],"duration_ms":duration_ms,"guild_cost":row[10],"discount":tab[5]>0,"exists":not item.is_empty()}
	update_funds([output],funds)
	return output

static func update_funds(offers:Array,funds:Array):
	for entry in offers:
		var currency:int = entry.shop.currency
		if entry.guild_cost>0 or entry.shop.listing[11]>0:
			entry.maximum = 1000
			continue
		var available := 0
		if currency in [0,1,2,3] and currency<funds.size() and entry.price>0:
			available = int(funds[currency]/float(entry.price))
		entry.maximum = available if entry.limit in [-1,3] else mini(available,entry.remaining)

static func preview(row:Dictionary,token:bool=false) -> Dictionary:
	var source := {1:-1,2:row[2],3:-1,4:0,7:0,9:1,10:row[4],11:-1,12:100,13:row[3]}
	if token or row[9]>0:
		var until:int = int(Time.get_unix_time_from_system())+Time.get_time_zone_from_system().bias*60+row[9]*60
		source[6] = Time.get_datetime_string_from_unix_time(until,true)
	return source

static func view(state:Dictionary,items:Dictionary,funds:Array,npc:bool=true) -> Dictionary:
	var tab:Dictionary = state.tab
	var offers := []
	var expires := 0
	if npc and tab.get(7) is String and not tab[7].is_empty():
		expires = Dates.milliseconds(tab[7])
	var duration := expires-Dates.milliseconds(Time.get_datetime_string_from_system(false)) if expires else 0
	if tab[3]:
		for row in tab[3]:
			var listing:Dictionary = row
			if expires:
				listing = row.duplicate()
				listing[13] = 3
			var entry := offer(tab,listing,items.get(str(row[2]),{}),funds,duration)
			if npc:
				if not entry.exists:
					continue
				entry.source = preview(listing)
				var monetary:bool = tab[4] in [0,1,2,3]
				entry.unit_text = Format.money(entry.price) if monetary else str(entry.price)
				entry.old_text = Format.money(entry.original) if monetary else str(entry.original)
				if entry.limit not in [-1,3]:
					entry.source[9] = mini(1,entry.remaining)
				var payment:Dictionary = items.get(str(row[11]),{})
				entry.exchange = payment.get("Name","") if row[11]>0 else ""
			offers.append(entry)
	return {"open":state.open,"name":tab[1],"currency":tab[4],"offers":offers,"returns":stock(tab[8],items,true)}

static func stock(goods,items:Dictionary,recover:bool) -> Array:
	var bridge := Commerce.bridge()
	if not bridge or not goods is Array:
		return script_stock(goods,items,recover)
	var result:Array = bridge.stock(goods,items,recover)
	if Commerce.mode=="native":
		return result
	var expected := script_stock(goods,items,recover)
	Commerce.compare("stock",result,expected)
	return expected

static func script_stock(goods,items:Dictionary,recover:bool) -> Array:
	var rows := []
	if goods is Array:
		var source:Array = goods if recover else preload("res://game/bag_grid.gd").rows(goods,items)
		for entry in source:
			var item:Dictionary = items.get(str(entry[2]),{})
			if not item:
				continue
			var enabled:bool = Inventory.can_sell(item,entry[4])
			rows.append({"source":entry,"id":entry[1],"name":item.Name,"amount":entry[9],"locked":entry[10]==1,
				"price":maxi(1,item.Price),"allowed":recover or enabled})
	return rows

# NPCs buy a whole stack. Buyback displays one catalog price and uses
# the item's binding to choose silver, independent of the shop currency.
static func counter(game,session:Dictionary,context:Dictionary) -> Dictionary:
	const Cells = preload("res://game/bag_items.gd")
	var bag:Dictionary = Cells.decorate(game.bag(),game.items,context)
	bag.reload = session.bag_events.any(func(change):return change.get("reload",false))
	for cell in bag.slots.values():
		var row:Dictionary = cell.source
		var item:Dictionary = game.items[str(row[2])]
		cell.actions = []
		if Inventory.can_sell(item,row[4]):
			var key := {"owner":session.local_id,"id":row[2],"slot":row[11],"count":row[9],
				"bind":row[10],"forge":row[4]}
			cell.actions.append({"label":"Bán","intent":{"op":"shop","action":"sell","id":row[1],"key":key}})
	if session.shop:
		if session.shop.open:
			var cards := {"slots":{}}
			if session.shop.tab[3]:
				for listing in session.shop.tab[3]:
					if game.items.has(str(listing[2])):
						cards.slots[listing[1]] = game.describe_item(preview(listing),1)
			bag.cards = Cells.decorate(cards,game.items,context).slots
		var restored := {"slots":{}}
		for entry in stock(session.shop.tab[8],game.items,true):
			var cell:Dictionary = game.describe_item(entry.source,entry.amount)
			cell.cost = Format.money(entry.price)+(" bạc khóa" if entry.locked else " bạc")
			restored.slots[entry.id] = cell
		Cells.decorate(restored,game.items,context)
		bag.buyback = restored.slots.values()
	return bag

static func icon(item:Dictionary,icons:Dictionary) -> Array:
	return icons.get(item.get("IconBundleDir","")+"/"+item.get("Icon",""),[])

static func catalog(source:Dictionary,items:Dictionary,funds:Array,goods=null,icons:Dictionary={}) -> Dictionary:
	var result := {1:[],2:[],3:[],"funds":funds.duplicate()}
	for group in [1,2]:
		if not source.get(group):
			continue
		for tab in source[group]:
			var state := view({"tab":tab,"open":true},items,funds,false)
			state.id = tab[2]
			for row in state.offers:
				var listing:Dictionary = row.shop.listing
				row.source = preview(listing,true)
				row.source[10] = 0 if state.currency==2 else 1
				var item:Dictionary = items.get(str(listing[2]),{})
				var payment:Dictionary = items.get(str(listing[11]),{})
				row.card = {"id":listing[2],"name":row.name,"count":1,"icon":icon(item,icons),
					"unbound":state.currency==2 and not item.get("IsEquip",false)}
				row.exchange = payment.get("Name","")
				row.exchange_icon = icon(payment,icons)
				row.old_text = Format.money(row.original)
			result[group].append(state)
	if source.get(3):
		for product in source[3]:
			result[3].append({"id":product[1],"name":product[2] if product[2] is String else "",
				"hint":product[3] if product.get(3) is String else "","icon":product[4] if product.get(4) is String else "",
				"recommended":product[5],"price":product[6],"amount":Format.number(product[6])+" đ"})
	replace_coupons(result,goods,items,icons)
	return result

static func balance(data:Dictionary,funds:Array):
	data.funds = funds.duplicate()
	for group in [1,2]:
		for tab in data[group]:
			update_funds(tab.offers,funds)

static func replace_coupons(data:Dictionary,goods,items:Dictionary,icons:Dictionary):
	data.coupons = []
	if goods is Array:
		for row in goods:
			var item:Dictionary = items.get(str(row[2]),{})
			if Inventory.coupon(item):
				data.coupons.append({"id":row[1],"name":item.Name,"discount":int(item.ItemValue),
					"icon":icon(item,icons),"source":row})
	# The affordability check uses the undiscounted unit price. Coupons
	# round each unit before multiplication and never increase the limit.
	for group in [1,2]:
		for tab in data[group]:
			for row in tab.offers:
				row.prices = {-1:row.price}
				row.display_prices = {-1:Format.money(row.price)}
				for coupon in data.coupons:
					var price := cost(row.price,1,coupon.discount)
					row.prices[coupon.id] = price
					row.display_prices[coupon.id] = Format.money(price)

static func cost(price:int,quantity:int,discount:int) -> int:
	return int((100-discount)*price/100.0)*quantity

static func stall(state:Dictionary,goods,items:Dictionary,icons:Dictionary={},rating=null) -> Dictionary:
	const Stall = preload("res://game/stall_items.gd")
	if state.mode=="name":
		return state
	var tab:Dictionary = state.data
	var listed := []
	if tab[5] and tab[6]:
		listed = Stall.listings(stock(tab[5],items,true),tab[6])
	var bag := stock(goods,items,false) if state.mode=="sell" else []
	if rating!=null:
		bag = Stall.decorate(bag,items,icons,rating)
		listed = Stall.decorate(listed,items,icons,rating)
	return {"mode":state.mode,"vendor":tab[2],"title":tab[4] if tab[4] else (tab[3] if tab[3] else ""),"items":bag,"listed":listed}

static func approach(hero:Vector2,seller:Vector2,terrain) -> Dictionary:
	var distance := hero.distance_to(seller)
	if distance<=50:
		return {"open":true}
	var destination := Coordinates.approach(hero,seller)
	if not terrain.walkable(destination):
		destination = seller
	if not terrain.walkable(destination):
		return {"warning":"Vị trí này không đến được!"}
	return {"walk":destination}
