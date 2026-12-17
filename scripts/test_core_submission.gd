extends SceneTree

# Item submission forms from ktmcore gameplay/bag Submission against the
# GDScript record: both form kinds, placement limits, gear replacement,
# warnings, bag refreshes that keep or drop placed rows, and the bag view.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Submission = preload("res://game/submission.gd")
const RUNS := 200
const STEPS := 60
const ITEMS := {
	"10":{"Name":"Giáp","IsEquip":true,"IconBundleDir":"Icon/A","Icon":"a"},
	"11":{"Name":"Đá","IsEquip":false,"IconBundleDir":"Icon/B","Icon":"b"},
	"12":{"Name":"Bùa","Icon":"c"},
	"13":{"Name":"Kiếm","IsEquip":true}}
const ICONS := {"Icon/A/a":[1],"Icon/B/b":[2],"Icon/EquipIcon1.unity3d/hoicham":[3]}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("submission %s: %s != %s"%[label,actual,expected])

func goods(rng:RandomNumberGenerator) -> Array:
	var rows := []
	for i in rng.randi_range(0,22):
		var row := {1:rng.randi_range(1,24),2:[10,11,11,12,13,14][rng.randi_range(0,5)],
			3:-1 if rng.randi_range(0,7) else 2,9:rng.randi_range(0,3) if rng.randi_range(0,5) else 1}
		if rng.randi_range(0,9)==0:
			row[7] = 1
		if rng.randi_range(0,1):
			row[10] = rng.randi_range(0,1)
		if rng.randi_range(0,3):
			row[11] = rng.randi_range(-1,30)
		if rng.randi_range(0,1):
			row[12] = rng.randi_range(0,16)
		rows.append(row)
	return rows

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 50079
	var placed := 0
	var orders := 0
	for run in RUNS:
		var tested := Submission.new()
		var plain := Submission.new()
		plain.mirror = null
		var bag := goods(rng)
		for step in STEPS:
			var icons := ICONS if rng.randi_range(0,2) else {}
			match 0 if step==0 else rng.randi_range(0,9):
				0:
					var gear := rng.randi_range(0,1)==0
					var form := {"name":"submission","open":true,"command":50079 if gear else 50078,
						"title":"T","message":"M","detail":"D","required":rng.randi_range(0,1)==0 or not gear,
						"tag":"tag%d"%step}
					tested.open(form,bag,ITEMS)
					plain.open(form,bag,ITEMS)
				1:
					if rng.randi_range(0,2)==0:
						bag = goods(rng)
					else:
						# Keep most rows so placed items survive or change template.
						# A changed item arrives as a new row under the same database id.
						for i in bag.size():
							if rng.randi_range(0,4)==0:
								var row:Dictionary = bag[i].duplicate()
								row[2] = [10,11,12][rng.randi_range(0,2)]
								bag[i] = row
						if bag and rng.randi_range(0,1):
							bag.remove_at(rng.randi_range(0,bag.size()-1))
					tested.sync(bag)
					plain.sync(bag)
				2,3,4,5:
					var db := rng.randi_range(0,25)
					expect(tested.put(db),plain.put(db),"put %d"%db)
				6,7:
					var key := rng.randi_range(-1,15)
					tested.remove(key)
					plain.remove(key)
				8:
					var order := tested.submit()
					expect(order,plain.submit(),"submit")
					if not order.has("warning"):
						orders += 1
				9:
					pass
			var capacity := rng.randi_range(-1,28)
			var view := tested.view(icons,capacity)
			expect(view,plain.view(icons,capacity),"view")
			placed += view.placed.size()
	if orders<100 or placed<1000:
		push_error("submission coverage: %d orders, %d placed cells"%[orders,placed])
		failures += 1
	if failures:
		print("FAIL submission %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS submission %s %d checks %d orders"%[mode,checks,orders])
	quit()
