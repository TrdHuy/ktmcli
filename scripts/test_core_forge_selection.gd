extends SceneTree

# Forge window events from ktmcore gameplay/bag ForgeEvent against the
# GDScript record: owners, picks that went stale when the bag changed, and
# submissions whose selection no longer matches the bag.
const Selection = preload("res://src/game/forge_selection.gd")
const SelectionOld = preload("../out/baseline/game/forge_selection.gd")
const Grid = preload("res://src/game/bag_grid.gd")
const GridOld = preload("../out/baseline/game/bag_grid.gd")
const RUNS := 4000
const ITEMS := {"10":{},"11":{},"12":{}}

var mode := "native"
var checks := 0
var failures := 0

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func goods(rng:RandomNumberGenerator) -> Array:
	var rows := []
	for db in range(1,9):
		if rng.randi_range(0,4)==0:
			continue
		var row := {1:db,2:pick(rng,[10,11,12]),3:-1,9:rng.randi_range(1,3),11:db}
		if rng.randi_range(0,1):
			row[10] = rng.randi_range(0,1)
		if rng.randi_range(0,1):
			row[4] = rng.randi_range(0,3)
		if rng.randi_range(0,1):
			row[14] = {0:pick(rng,["1|2","3|4"]),2:pick(rng,["x","y"])}
		rows.append(row)
	return rows

# A later bag: some rows change one field, some disappear.
func change(rng:RandomNumberGenerator,rows:Array) -> Array:
	var result := []
	for row in rows:
		if rng.randi_range(0,9)==0:
			continue
		var copy:Dictionary = row.duplicate(true)
		if rng.randi_range(0,5)==0:
			match rng.randi_range(0,4):
				0: copy[9] += 1
				1: copy[10] = 1-copy.get(10,0)
				2: copy[4] = copy.get(4,0)+1
				3: copy[14] = {0:"9|9",2:"x"}
				4: copy[2] = 11 if copy[2]==10 else 10
		result.append(copy)
	return result

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 50047
	var passed := 0
	for run in RUNS:
		var before := goods(rng)
		var stock := GridOld.script_stock(before,ITEMS)
		var ids := stock.keys()
		var target:int = pick(rng,ids+[-1]) if ids else -1
		var slots := {}
		for i in rng.randi_range(0,3):
			if ids:
				slots[i] = pick(rng,ids)
		var kind := rng.randi_range(0,2)
		var role := 7
		var event := {"action":pick(rng,["close","add","remove","submit","submit","kind"]),
			"owner":role if rng.randi_range(0,9) else 8}
		if rng.randi_range(0,19)==0:
			event.erase("owner")
		match event.action:
			"add":
				var id:int = pick(rng,ids+[99]) if ids else 99
				event.id = id
				event.key = Selection.key(stock[id]) if stock.has(id) else [id,10,0,1,0,0,{}]
			"remove":
				var index:int = pick(rng,[-1]+slots.keys()+[5])
				var id:int = target if index==-1 else slots.get(index,-1)
				event.index = index
				event.key = Selection.key(stock[id]) if stock.has(id) else [id,10,0,1,0,0,{}]
			"submit":
				event.selection = Selection.snapshot(target,slots,stock,kind if rng.randi_range(0,9) else kind+1)
		var after := before if rng.randi_range(0,2)==0 else change(rng,before)
		var session := {"local_id":role,"goods":after}
		var result:bool = Selection.check(event,session,ITEMS,target,slots,kind)
		checks += 1
		if result!=SelectionOld.script_check(event,session,ITEMS,target,slots,kind):
			failures += 1
			if failures<=5:
				push_error("forge_selection %s %s %s %s"%[event,target,slots,after])
		if result:
			passed += 1
	if passed<RUNS/3 or passed>RUNS*9/10:
		push_error("forge_selection accepted %d of %d"%[passed,RUNS])
		failures += 1
	if failures:
		print("FAIL forge_selection %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS forge_selection %s %d checks %d accepted"%[mode,checks,passed])
	quit()
