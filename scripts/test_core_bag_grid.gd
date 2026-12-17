extends SceneTree

# Bag grid order from ktmcore gameplay/bag BagGrid against the GDScript
# record: slot, site and count filters, indexed and unindexed rows, repeated
# indices and database ids, unknown templates, and the returned references.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Grid = preload("res://game/bag_grid.gd")
const RUNS := 3000
const ITEMS := {"10":{},"11":{},"12":{}}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual:bool,label:String):
	checks += 1
	if not actual:
		failures += 1
		if failures<=5:
			push_error("bag_grid "+label)

func same(left:Array,right:Array) -> bool:
	if left.size()!=right.size():
		return false
	for i in left.size():
		if not is_same(left[i],right[i]):
			return false
	return true

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2929
	var kept := 0
	for run in RUNS:
		var goods := []
		for i in rng.randi_range(0,14):
			if rng.randi_range(0,19)==0:
				goods.append({} if rng.randi_range(0,1) else null)
				continue
			var row := {1:rng.randi_range(1,8),2:[10,11,12,13][rng.randi_range(0,3)],
				3:-1 if rng.randi_range(0,5) else rng.randi_range(0,3),9:rng.randi_range(0,2) if rng.randi_range(0,3)==0 else 1}
			if rng.randi_range(0,7)==0:
				row[7] = rng.randi_range(1,2)
			if rng.randi_range(0,3):
				row[11] = rng.randi_range(-2,10)
			goods.append(row)
		var rows := Grid.rows(goods,ITEMS)
		var expected := Grid.script_rows(goods,ITEMS)
		expect(same(rows,expected),"rows %s"%[goods])
		var stock := Grid.stock(goods,ITEMS)
		var reference := Grid.script_stock(goods,ITEMS)
		expect(stock.keys()==reference.keys() and same(stock.values(),reference.values()),"stock %s"%[goods])
		kept += rows.size()
	expect(Grid.rows(null,ITEMS).is_empty() and Grid.stock({},ITEMS).is_empty(),"not an array")
	if kept<5000:
		push_error("bag_grid kept only %d rows"%kept)
		failures += 1
	if failures:
		print("FAIL bag_grid %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS bag_grid %s %d checks %d rows"%[mode,checks,kept])
	quit()
