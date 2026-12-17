extends SceneTree

# Bag rules from ktmcore state/inventory against the GDScript originals:
# attribute arithmetic, eligibility, cell flags and actions, worn and bag
# indexes, counts, sale and enhancement limits on seeded goods.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Attributes = preload("res://game/attributes.gd")
const Inventory = preload("res://game/inventory.gd")
const BagItems = preload("res://game/bag_items.gd")
const RUNS := 3000

var mode := Core.mode("scene")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("bag %s: %s != %s"%[label,actual,expected])

func attribute(rng:RandomNumberGenerator):
	if rng.randi_range(0,9)==0:
		return null
	var limit:int = [5,40000,2147483647][rng.randi_range(0,2)]
	return Attributes.make(rng.randi_range(1,2),[rng.randi_range(-limit,limit),rng.randi_range(-limit,limit),
		[0,-2147483648,rng.randi_range(-limit,limit)][rng.randi_range(0,2)]])

func item(rng:RandomNumberGenerator) -> Dictionary:
	var requirements := []
	for i in rng.randi_range(0,3):
		requirements.append({"ReqPropType":[1,5,6,7,8,2][rng.randi_range(0,5)],"ReqPropValue":rng.randi_range(0,3)})
	return {"ItemID":rng.randi_range(1,6),"BindType":rng.randi_range(0,4),"Level":rng.randi_range(1,11),
		"DetailType":rng.randi_range(-1,20),"ParticularType":rng.randi_range(1548,1556),"IsEquip":rng.randi_range(0,1)==1,
		"IsMedicine":rng.randi_range(0,3)==0,"IsScriptItem":rng.randi_range(0,3)==0,"IsArtifact":rng.randi_range(0,3)==0,
		"ListReqProp":requirements,"Name":"Vật phẩm"}

func goods(rng:RandomNumberGenerator) -> Dictionary:
	return {1:rng.randi_range(1,999),2:rng.randi_range(1,6),3:rng.randi_range(-2,18),6:"",7:rng.randi_range(0,1),
		9:rng.randi_range(0,3),10:rng.randi_range(0,2),11:rng.randi_range(0,9),12:rng.randi_range(0,5),
		16:rng.randi_range(1,8),17:2,26:3}

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1554
	var tested := Inventory.new()
	var plain := Inventory.new()
	plain.mirror = null
	expect(tested.mirror!=null,mode!="script","mirror")
	var factions := {"0":{"Elemental":1},"1":{"Elemental":2},"2":{}}
	for run in RUNS:
		var a = attribute(rng)
		var b = attribute(rng) if rng.randi_range(0,2) else rng.randi_range(-5,5)
		var op:String = ["+","-","*","/","%"][rng.randi_range(0,4)]
		expect(Attributes.combine(a,op,b),Attributes.script_combine(a,op,b),"combine %s"%op)
		var c = attribute(rng)
		expect(Attributes.same(a,c),Attributes.script_same(a,c),"same")
		expect(Attributes.different(a,c),Attributes.script_different(a,c),"different")
		var entry := item(rng)
		var context := {"route":rng.randi_range(0,3),"level":rng.randi_range(0,3),"faction":rng.randi_range(-1,3),
			"sex":rng.randi_range(0,1),"factions":factions,"reserve":rng.randi_range(0,1)==1}
		expect(BagItems.eligible(entry,context),BagItems.script_eligible(entry,context),"eligible")
		var seconds := rng.randi_range(-10,300000)
		expect(BagItems.duration(seconds),BagItems.script_duration(seconds),"duration")
		var row := goods(rng)
		var units := rng.randi_range(0,25)
		var cell:Dictionary = Core.route("scene",&"KtmBag","bag cell",func(core): return BagItems.core_cell(core,row,entry,context,units),
			BagItems.script_cell.bind(row,entry,context,units))
		expect(cell,BagItems.script_cell(row,entry,context,units),"cell")
		var forge := rng.randi_range(0,2)
		expect(Inventory.can_sell(entry,forge),Inventory.script_can_sell(entry,forge),"sell")
		expect(Inventory.can_sell({},forge),Inventory.script_can_sell({},forge),"sell empty")
		expect([Inventory.usable(entry),Inventory.coupon(entry),Inventory.enhanceable(entry)],
			[Inventory.script_usable(entry),Inventory.script_coupon(entry),Inventory.script_enhanceable(entry)],"item kind")
		var catalog := {str(rng.randi_range(1,8)):{}}
		expect(Inventory.weapon(row,catalog),Inventory.script_weapon(row,catalog),"weapon")
		expect(Inventory.weapon({},catalog),Inventory.script_weapon({},catalog),"weapon empty")
		if run%10==0:
			var list := []
			for i in rng.randi_range(0,12):
				list.append(goods(rng) if rng.randi_range(0,8) else null)
			tested.load_role(list)
			plain.load_role(list.duplicate())
			expect([tested.worn,tested.slots],[plain.worn,plain.slots],"index")
			var recipes := []
			for i in rng.randi_range(0,3):
				recipes.append({"ProductEquipID":rng.randi_range(1,6)})
			tested.set_recipes(recipes)
			plain.set_recipes(recipes)
		if tested.entries and rng.randi_range(0,4)==0:
			# The goods list is shared with the role and changes between loads.
			var extra := goods(rng)
			tested.entries.append(extra)
			plain.entries.append(extra.duplicate())
		var position := rng.randi_range(-2,18)
		var id := rng.randi_range(1,6)
		expect(tested.first(position),plain.first(position),"first")
		expect(tested.has_item(id),plain.has_item(id),"has")
		expect(tested.count(id),plain.count(id),"count")
		expect(tested.limit(entry),plain.limit(entry),"limit")
	if failures:
		print("FAIL bag %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS bag %s %d checks"%[mode,checks])
	quit()
