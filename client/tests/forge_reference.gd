extends RefCounted

static func run(enhance,refine,cases:Array,items:Dictionary,upgrades:Dictionary):
	enhance.inventory.set_recipes(upgrades.recipes)
	var quoted := 0
	for data in cases:
		var source := int(data.source)
		var book := int(data.book)
		var product := int(data.product)
		var level := int(data.level)
		var slots := {}
		var stock := {1:{2:source,4:level},2:{2:book},3:{2:product,4:level}}
		for i in data.ids.size():
			slots[i] = i+4
			stock[i+4] = {2:int(data.ids[i])}
		refine.recipes = {source:{book:[product]}}
		refine.target = 1
		refine.recipe = 2
		refine.slots = slots
		refine.stock = stock
		var price:Dictionary = refine.quote(items,upgrades.values)
		assert(price.money==data.fee and price.rate==data.rate,str(data))
		if data.next==null:
			continue
		enhance.target = 3
		enhance.slots = slots
		enhance.stock = stock
		var cost:Dictionary = enhance.requirement(items,upgrades.values)
		assert(cost.money==data.next.nMoney and cost.rate==data.next.nTrueProb,str(data))
		assert(mini(cost.rate,100)==data.next.nProb)
		var displayed:Dictionary = enhance.quote(items,upgrades.values)
		assert(displayed==({"money":0,"rate":0} if slots.is_empty() else cost))
		quoted += 1
	assert(cases.size()==11*17*3 and quoted>0)
	print("PASS refinement quotes ",cases.size(),", enhancement quotes ",quoted)

static func appearance(render,gear,parts:Dictionary,items:Dictionary,row:Dictionary):
	var id := int(row.id)
	for sex in 2:
		var layers:Dictionary = render.wardrobe(parts,items,sex==0,[id,id,id,id,id],true)
		assert([layers.Armor,layers.Weapon,layers.Head,layers.Mantle,layers.Rider]==row.parts[sex],str(id))
	var stars := 0 if not row.stars else int(row.stars.StarLevel)
	assert(gear.tier(stars)==row.glow,str(id))
