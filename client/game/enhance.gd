extends RefCounted

const Core = preload("res://game/forge_core.gd")

const Inventory = preload("res://game/inventory.gd")
const Format = preload("res://game/tasks.gd")
const CAPACITY := 15
var inventory = Inventory.new()
const Selection = preload("res://game/forge_selection.gd")
var owner := 0
var hidden := {}
var opened := false
var free_mode := false
var currency := 0
var target := -1
var slots := {}
var stock := {}

func selection(id:int) -> Dictionary:
	return {"target":id,"kind":currency,"free":free_mode,"slots":slots,"stock":stock,"refined":inventory.refined}

func clear():
	opened = false
	free_mode = false
	currency = 0
	target = -1
	slots.clear()
	stock.clear()
	hidden.clear()

static func crystal(item:Dictionary) -> bool:
	return item.Category==0 and item.Genre==18 and item.DetailType==1 and int(item.ParticularType) in [1,114]

static func equipment(item:Dictionary) -> bool:
	return item.Genre>=1 and item.Genre<=4

func sync(goods,items:Dictionary):
	stock = preload("res://game/bag_grid.gd").stock(goods,items)
	if not stock.has(target) or not equipment(items[str(stock[target][2])]):
		target = -1
	for i in slots.keys():
		if not stock.has(slots[i]) or not crystal(items[str(stock[slots[i]][2])]):
			slots.erase(i)

func validate(id:int,items:Dictionary) -> String:
	var bridge := Core.bridge()
	if not bridge:
		return script_validate(id,items)
	var actual:String = bridge.validate(selection(id),items)
	if Core.mode=="native":
		return actual
	var expected := script_validate(id,items)
	Core.compare("enhance.validate",actual,expected)
	return expected

func script_validate(id:int,items:Dictionary) -> String:
	if not stock.has(id):
		return "Trang bị không tồn tại!"
	var item:Dictionary = items.get(str(stock[id][2]),{})
	if item.is_empty():
		return "Trang bị không tồn tại!"
	if not equipment(item) or not Inventory.enhanceable(item):
		return "Trang bị này không thể cường hóa!"
	if stock[id][4]>=inventory.limit(item):
		return "Trang bị này đã cường hóa tới cấp độ tối đa!"
	return ""

func add(id:int,items:Dictionary) -> String:
	if not stock.has(id):
		return "Trang bị không tồn tại!"
	if crystal(items[str(stock[id][2])]):
		if slots.values().has(id):
			return ""
		for i in CAPACITY:
			if not slots.has(i):
				slots[i] = id
				return ""
		hidden[id] = true
		return "Túi Huyền Tinh đã đầy, không thể đặt thêm vào!"
	if target!=-1:
		return "Hãy gỡ trang bị hiện tại xuống trước!"
	var warning := validate(id,items)
	if warning.is_empty():
		target = id
	return warning

func quote(items:Dictionary,prices:Dictionary) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_quote(items,prices)
	var actual:Dictionary = bridge.quote(50047,selection(target),items,prices,false)
	if Core.mode=="native":
		return actual
	var expected := script_quote(items,prices)
	Core.compare("enhance.quote",actual,expected)
	return expected

func script_quote(items:Dictionary,prices:Dictionary) -> Dictionary:
	# The panel shows zero before stones are added. The underlying material
	# calculation still supplies a fee for an empty set.
	if slots.is_empty() or script_validate(target,items):
		return {"money":0,"rate":0}
	return script_requirement(items,prices)

func requirement(items:Dictionary,prices:Dictionary) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_requirement(items,prices)
	var actual:Dictionary = bridge.quote(50047,selection(target),items,prices,true)
	if Core.mode=="native":
		return actual
	var expected := script_requirement(items,prices)
	Core.compare("enhance.requirement",actual,expected)
	return expected

func script_requirement(items:Dictionary,prices:Dictionary) -> Dictionary:
	var result := {"money":0,"rate":0}
	var equip:Dictionary = stock.get(target,{})
	if not equip or not items.has(str(equip[2])) or not equipment(items[str(equip[2])]):
		return result
	var need := 0
	for step in prices.List_Enhance_Value:
		if int(step.EnhanceTimes)==equip[4]+1:
			need = int(step.Value)
			break
	var factor := 1
	for entry in prices.List_Equip_Type_Rate:
		if entry.EquipType==items[str(equip[2])].DetailType:
			# Integer division is intentional, e.g. a rate of 150 gives 1.
			factor = int(entry.Value)/100
			break
	var cost := factor*need
	if cost<=0:
		return result
	var total := 0
	for id in slots.values():
		if not stock.has(id) or not items.has(str(stock[id][2])):
			return result
		var item:Dictionary = items[str(stock[id][2])]
		if crystal(item):
			total += int(item.ItemValue)
	result.money = int(cost*0.1)
	result.rate = floori(float(total)/(cost-result.money)*100.0)
	return result

func submit(session:Dictionary,items:Dictionary,prices:Dictionary) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_submit(session,items,prices)
	var actual:Dictionary = bridge.submit(50047,selection(target),items,prices,session)
	if Core.mode=="native":
		return actual
	var expected := script_submit(session,items,prices)
	Core.compare("enhance.submit",actual,expected)
	return expected

func script_submit(session:Dictionary,items:Dictionary,prices:Dictionary) -> Dictionary:
	if target==-1:
		return {"warning":"Hãy đặt vào trang bị cần cường hóa!"}
	var warning := script_validate(target,items)
	if warning:
		return {"warning":warning}
	var order := {"command":50047,"item":target,"stones":[],"currency":currency}
	if free_mode:
		return {"order":order}
	if slots.is_empty():
		return {"warning":"Hãy đặt vào Huyền Tinh!"}
	var price := script_quote(items,prices)
	if price.rate<10:
		return {"warning":"Tỷ lệ cường hóa quá thấp!"}
	if price.rate>=120:
		return {"warning":"Tỷ lệ cường hóa quá cao, xin đừng lãng phí Huyền Tinh!"}
	if currency==0 and session.locked<price.money:
		return {"warning":"Số bạc khóa mang theo không đủ để cường hóa!"}
	if currency==1 and session.money<price.money:
		return {"warning":"Số bạc mang theo không đủ để cường hóa!"}
	for i in CAPACITY:
		if slots.has(i):
			order.stones.append(slots[i])
	return {"order":order}

static func describe(row:Dictionary,items:Dictionary) -> Dictionary:
	var item:Dictionary = items[str(row[2])]
	var title:String = item.Name
	if equipment(item) and row[4]>0:
		title += " +%d"%row[4]
	return {"row":row,"key":Selection.key(row).duplicate(true),"db":row[1],"name":title,"count":row[9],"index":row[11],
		"icon":item.get("IconBundleDir","")+"/"+item.get("Icon",""),"enabled":crystal(item) or equipment(item)}

func view(items:Dictionary,prices:Dictionary) -> Dictionary:
	var price := quote(items,prices)
	var text := "%d%%"%price.rate
	var data := {"kind":currency,"preview":text,"fee":Format.money(price.money),"target":{},"stones":{},"bag":[]}
	var chosen := slots.values()
	for id in stock:
		if id==target:
			data.target = describe(stock[id],items)
		elif not chosen.has(id) and not hidden.has(id):
			data.bag.append(describe(stock[id],items))
	for i in slots:
		data.stones[i] = describe(stock[slots[i]],items)
	data.owner = owner
	data.selection = Selection.snapshot(target,slots,stock,currency)
	data.bag.sort_custom(func(a,b):return a.index<b.index)
	return data

func tick(session:Dictionary,items:Dictionary,upgrades:Dictionary,events:Array) -> Dictionary:
	var result := {}
	var dirty := false
	for window in session.windows:
		if window.name!="UIEnhance":
			continue
		if not window.open:
			clear()
			result.close = true
		elif not opened:
			opened = true
			owner = session.get("local_id",0)
			result.opening = true
			free_mode = window.get("args") is Array and not window.args.is_empty() and window.args[0]==1000
			inventory.set_recipes(upgrades.recipes)
			dirty = true
			result.erase("close")
	if not opened:
		return result
	if owner!=session.get("local_id",0):
		clear()
		return {"close":true}
	if dirty or session.bag_events:
		sync(session.goods,items)
		dirty = true
	for reply in session.forge_results:
		if reply.command==50047 and reply.get("clear",false):
			slots.clear()
			if reply.get("refresh",false):
				sync(session.goods,items)
			result.flash = reply.get("effect",false)
			dirty = true
	for event in events:
		if event.action in ["add","remove"]:
			result.dismiss_item = true
		if not Selection.check(event,session,items,target,slots,currency):
			sync(session.goods,items)
			dirty = true
			continue
		match event.action:
			"close":
				clear()
				return {"close":true}
			"kind":
				currency = event.kind
			"add":
				var warning := add(event.id,items)
				if warning:
					result.dismiss_item = false
					result.warning = warning
					dirty = true
					continue
			"remove":
				if event.index==-1:
					target = -1
				else:
					slots.erase(event.index)
			"submit":
				result.merge(submit(session,items,upgrades.values))
				continue
		dirty = true
	if dirty:
		result.view = view(items,upgrades.values)
	return result
