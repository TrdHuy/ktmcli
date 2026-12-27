extends RefCounted

const Enhance = preload("enhance.gd")
const Format = preload("tasks.gd")
const Selection = preload("forge_selection.gd")
static var forge_core := KtmForge.new()
const EQUIPMENT := -1
const RECIPE := -3
var opened := false
var owner := 0
var hidden := {}
var recipes := {}
# Phí riêng của từng công thức: [trang bị nguồn, luyện hóa đồ, thành phẩm] -> bạc. ktmcore chỉ tính phần theo cấp cường hóa.
var fees := {}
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
	fees.clear()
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
	stock = preload("bag_grid.gd").stock(goods,items)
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
	var price:Dictionary = forge_core.quote(50137,selection(),items,prices,false)
	price.money += recipe_fee()
	return price

func recipe_fee() -> int:
	var products := options()
	return fees.get([stock[target][2],stock[recipe][2],products[choice]],0) if choice<products.size() else 0

func learn(row:Dictionary):
	var source := int(row.SourceEquipID)
	var book := int(row.RecipeItemID)
	var product := int(row.ProductEquipID)
	recipes.get_or_add(source,{}).get_or_add(book,[]).append(product)
	fees[[source,book,product]] = int(row.get("Fee",0))

func submit(items:Dictionary,prices:Dictionary) -> Dictionary:
	return forge_core.submit(50137,selection(),items,prices,{})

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
				learn(row)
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
