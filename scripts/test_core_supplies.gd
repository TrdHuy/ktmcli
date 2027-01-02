extends SceneTree

# Automatic food and medicine, and the quick item slots, from ktmcore
# gameplay/consumables against the GDScript originals: changing goods and
# vitals, missing items, food buffs, picks, holds, uses, role changes, saves.
const Consumables = preload("res://src/game/consumables.gd")
const ConsumablesOld = preload("../out/baseline/game/consumables.gd")
const QuickItems = preload("res://src/game/quick_items.gd")
const QuickItemsOld = preload("../out/baseline/game/quick_items.gd")
const RUNS := 80
const STEPS := 200

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("supplies %s: %s != %s"%[label,actual,expected])

func catalogue(rng:RandomNumberGenerator) -> Dictionary:
	var items := {}
	for id in range(1,13):
		var item := {"Name":"Vật %d"%id,"IconBundleDir":"icons","Icon":"i%d"%(id%4),"Genre":[1,17,2][id%3],"DetailType":id%5}
		if id%4!=0:
			var stats := []
			if rng.randi_range(0,2):
				stats.append({"MagicName":"lifegrow_v","Value":rng.randi_range(0,500)})
			if rng.randi_range(0,2):
				stats.append({"MagicName":"managrow_v","Value":rng.randi_range(0,500)})
			if rng.randi_range(0,4)==0:
				stats.append({"MagicName":"other","Value":3})
			item.MedicineProp = stats
		items[str(id)] = item
	return items

func goods(rng:RandomNumberGenerator):
	if rng.randi_range(0,9)==0:
		return null
	var rows := []
	for i in rng.randi_range(0,8):
		rows.append({1:100+i,2:rng.randi_range(1,14),9:rng.randi_range(0,3),10:rng.randi_range(0,2)})
	return rows

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 100020
	var icons := {"icons/i0":[0],"icons/i1":[1],"icons/i2":[2]}
	for run in RUNS:
		var items := catalogue(rng)
		var tested := Consumables.new()
		var plain := ConsumablesOld.new()
		plain.mirror = null
		var quick := QuickItems.new()
		var reference := QuickItemsOld.new()
		reference.mirror = null
		var now := 0
		var auto := {1:{1:1,2:50,3:50,4:1,12:rng.randi_range(1,14),13:rng.randi_range(1,14)},4:{1:-1,2:rng.randi_range(-1,12)}}
		var mirror_auto := auto.duplicate(true)
		var role := 7
		for step in STEPS:
			now += rng.randi_range(0,1500)
			var stock = goods(rng)
			var session := {"auto_config":auto if rng.randi_range(0,9) else {},"goods":stock,
				"effects":[[0,100020]] if rng.randi_range(0,5)==0 else ([] if rng.randi_range(0,3) else null),
				"vitals":{} if rng.randi_range(0,6)==0 else {"values":[rng.randi_range(0,100),rng.randi_range(0,100)],"limits":[[0,100][rng.randi_range(0,1)],100]}}
			if rng.randi_range(0,10)==0:
				auto[1][4] = rng.randi_range(0,1)
				auto[1][1] = rng.randi_range(0,1)
			# Câu báo hết thức ăn cố ý khác bản gốc (KiemTheMobile#543), test_combat_checks.gd kiểm riêng.
			tested.hungry = false
			# Câu báo hết thuốc chỉ báo một lần (KiemTheMobile#546): quên đi để so việc chọn thuốc và lời báo của từng lượt.
			tested.told = []
			var used := tested.tick(now,session,items,true)
			var expected:Dictionary = plain.script_tick(now,session,items)
			for result in [used,expected]:
				result.get("messages",[]).erase(Consumables.NO_FOOD)
			expect(used,expected,"consumables")
			if rng.randi_range(0,30)==0:
				role += 1
			var events := []
			for i in rng.randi_range(0,2):
				var event := {"slot":rng.randi_range(0,3),"hold":rng.randi_range(0,3)==0}
				if rng.randi_range(0,2)==0:
					event.select = rng.randi_range(1,14)
					event.binding = rng.randi_range(0,1)
				events.append(event)
			var allowed := rng.randi_range(0,4)>0
			var mine := {"local_id":role,"auto_config":mirror_auto if rng.randi_range(0,15) else {},"goods":stock}
			var theirs := {"local_id":role,"auto_config":auto if mine.auto_config else {},"goods":stock}
			var got := quick.tick(mine,items,icons,allowed,events.duplicate(true),now)
			var want := reference.script_tick(theirs,items,icons,allowed,events.duplicate(true),now)
			expect(got.has("save"),want.has("save"),"quick save")
			got.erase("save")
			want.erase("save")
			expect(got,want,"quick")
			expect(mirror_auto[4],auto[4],"quick slots")
	if failures:
		print("FAIL supplies %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS supplies %s %d checks"%[mode,checks])
	quit()
