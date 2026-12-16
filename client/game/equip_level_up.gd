extends RefCounted

const Core = preload("res://game/forge_core.gd")

const Enhance = preload("res://game/enhance.gd")
const Format = preload("res://game/tasks.gd")
const Selection = preload("res://game/forge_selection.gd")
const EQUIPMENT := -1
const RECIPE := -3
var opened := false
var owner := 0
var hidden := {}
var recipes := {}
var stock := {}
var slots := {}
var target := -1
var recipe := -1
var choice := 0

func selection() -> Dictionary:
	return {"target":target,"kind":choice,"recipe":recipe,"options":options(),"slots":slots,"stock":stock}

func clear():
	opened = false
	recipes.clear()
	stock.clear()
	remove(EQUIPMENT)
	hidden.clear()
	choice = 0

func remove(index:int,manual:=false):
	if index==EQUIPMENT:
		target = -1
	if index==EQUIPMENT or index==RECIPE:
		recipe = -1
		# Unity clears the recipe first, then passes its null value to AddItem
		# instead of each stone. Keep only the grid omission until reopening.
		if manual:
			for id in slots.values():
				hidden[id] = true
		slots.clear()
	else:
		slots.erase(index)

func options() -> Array:
	if target==-1 or recipe==-1:
		return []
	return recipes.get(stock[target][2],{}).get(stock[recipe][2],[])

func sync(goods,items:Dictionary):
	stock = preload("res://game/bag_grid.gd").stock(goods,items)
	if not stock.has(target) or not recipes.has(stock[target][2]):
		remove(EQUIPMENT)
	elif not stock.has(recipe) or options().is_empty():
		remove(RECIPE)
	elif choice>=options().size():
		choice = 0
	for i in slots.keys():
		if not stock.has(slots[i]) or not Enhance.crystal(items[str(stock[slots[i]][2])]):
			slots.erase(i)

func allowed(id:int,items:Dictionary) -> bool:
	if hidden.has(id) or not stock.has(id) or id==target or id==recipe or slots.values().has(id):
		return false
	var key:int = stock[id][2]
	var item:Dictionary = items[str(key)]
	if Enhance.equipment(item):
		return recipes.has(key)
	if target==-1:
		return false
	if recipe==-1:
		return recipes[stock[target][2]].has(key)
	return Enhance.crystal(item)

func add(id:int,items:Dictionary) -> String:
	if not allowed(id,items):
		return ""
	if Enhance.equipment(items[str(stock[id][2])]):
		if target!=-1:
			return "Hãy gỡ trang bị hiện tại xuống trước!"
		target = id
	elif recipe==-1:
		recipe = id
		if options().size()==1:
			choice = 0
	else:
		for i in Enhance.CAPACITY:
			if not slots.has(i):
				slots[i] = id
				return ""
		return "Ô Huyền Tinh đã đầy!"
	return ""

func quote(items:Dictionary,prices:Dictionary) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_quote(items,prices)
	var actual:Dictionary = bridge.quote(50137,selection(),items,prices,false)
	if Core.mode=="native":
		return actual
	var expected := script_quote(items,prices)
	Core.compare("equip_level_up.quote",actual,expected)
	return expected

func script_quote(items:Dictionary,prices:Dictionary) -> Dictionary:
	var result := {"money":0,"rate":0,"product":{},"count":0}
	var products := options()
	if products.is_empty():
		return result
	result.count = products.size()
	var equip:Dictionary = stock[target]
	var forge:int = equip[4]
	var product:int = products[choice]
	if items.has(str(product)):
		result.product = {1:-1,2:product,3:-1,4:forge,9:1,10:1,11:-1,12:100,13:int(items[str(product)].get("Series",0))}
	if forge<=0:
		result.rate = 100
		return result
	var value := 0.0
	for step in prices.List_Enhance_Value:
		if step.EnhanceTimes<=forge:
			value += step.Value
	for factor in prices.List_Equip_Type_Rate:
		if factor.EquipType==items[str(equip[2])].DetailType:
			value *= factor.Value/100.0
			break
	if value<=0:
		return result
	# Unity stores each cost factor in single precision before multiplying the double value.
	var restore := 0.03 if forge in [12,13] else (0.05 if forge in [14,15,16] else 0.0)
	var factors := Vector2(0.1,restore)
	result.money = int(value*factors.x-value*factors.y)
	var total := 0
	for id in slots.values():
		total += int(items[str(stock[id][2])].ItemValue)
	result.rate = floori((value*8+total*10)/(value*9)*100)
	return result

func submit(items:Dictionary,prices:Dictionary) -> Dictionary:
	var bridge := Core.bridge()
	if not bridge:
		return script_submit(items,prices)
	var actual:Dictionary = bridge.submit(50137,selection(),items,prices,{})
	if Core.mode=="native":
		return actual
	var expected := script_submit(items,prices)
	Core.compare("equip_level_up.submit",actual,expected)
	return expected

func script_submit(items:Dictionary,prices:Dictionary) -> Dictionary:
	var price := script_quote(items,prices)
	if price.rate>120:
		return {"warning":"Bạn đã đặt vào quá nhiều Huyền Tinh, xin đừng lãng phí!"}
	if price.rate<100 or not price.product:
		return {}
	var stones := []
	for i in Enhance.CAPACITY:
		if slots.has(i):
			stones.append(slots[i])
	return {"order":{"command":50137,"item":target,"recipe":recipe,"stones":stones,"product":price.product[2]}}

func inputs() -> Dictionary:
	var selected := slots.duplicate()
	if recipe!=-1:
		selected[RECIPE] = recipe
	return selected

func view(items:Dictionary,prices:Dictionary) -> Dictionary:
	var price := quote(items,prices)
	var data := {"kind":choice,"count":price.count,"preview":"%d%%"%price.rate,"fee":Format.money(price.money),
		"owner":owner,"selection":Selection.snapshot(target,inputs(),stock,choice),
		"target":{},"recipe":{},"product":{},"stones":{},"bag":[],"ready":price.rate>=100 and not price.product.is_empty()}
	if price.product:
		data.product = Enhance.describe(price.product,items)
	for id in stock:
		var entry := Enhance.describe(stock[id],items)
		if id==target:
			data.target = entry
		elif id==recipe:
			entry.enabled = true
			data.recipe = entry
		elif not slots.values().has(id) and not hidden.has(id):
			entry.enabled = allowed(id,items)
			data.bag.append(entry)
	for i in slots:
		data.stones[i] = Enhance.describe(stock[slots[i]],items)
	data.bag.sort_custom(func(a,b):return a.index<b.index)
	return data

func tick(session:Dictionary,items:Dictionary,upgrades:Dictionary,events:Array) -> Dictionary:
	var result := {}
	var dirty := false
	for window in session.windows:
		if window.name!="UIEquipLevelUp":
			continue
		if not window.open:
			clear()
			result.close = true
		elif not opened:
			opened = true
			owner = session.get("local_id",0)
			result.opening = true
			for row in upgrades.recipes:
				recipes.get_or_add(int(row.SourceEquipID),{}).get_or_add(int(row.RecipeItemID),[]).append(int(row.ProductEquipID))
			dirty = true
			result.erase("close")
	if not opened:
		return result
	if owner!=session.get("local_id",0):
		clear()
		return {"close":true}
	for reply in session.forge_results:
		if reply.command==50137 and reply.get("close",false):
			clear()
			return {"close":true}
	if dirty or session.bag_events:
		sync(session.goods,items)
		dirty = true
	for event in events:
		if event.action in ["add","remove"]:
			result.dismiss_item = true
		if not Selection.check(event,session,items,target,inputs(),choice):
			sync(session.goods,items)
			dirty = true
			continue
		match event.action:
			"close":
				clear()
				return {"close":true}
			"kind":
				if event.kind>=0 and event.kind<options().size():
					choice = event.kind
			"add":
				var warning := add(event.id,items)
				if warning:
					result.dismiss_item = false
					result.warning = warning
					continue
			"remove":
				remove(event.index,true)
			"submit":
				result.merge(submit(items,upgrades.values))
				continue
		dirty = true
	if dirty:
		result.view = view(items,upgrades.values)
	return result
