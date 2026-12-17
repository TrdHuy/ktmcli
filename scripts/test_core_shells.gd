extends SceneTree

# The seashell wheel from ktmcore gameplay/shells Shells against the
# GDScript record: opens, repeated opens, bets, turns with their animation,
# prizes and exchanges, the history limit and the reward and stage labels.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Shells = preload("res://game/shells.gd")
const RUNS := 300
const STEPS := 60
const ITEMS := {"745":{"Name":"Rương [vàng]"},"746":{"Name":"Vỏ sò"},"186":{"Name":"Đá"}}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("shells %s: %s != %s"%[label,actual,expected])

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func config(rng:RandomNumberGenerator) -> Dictionary:
	var result := {"TreasurePosition":[3,14],"ExchangeSeashells":[],"Cells":[],"BetRates":{"Bet_2":1,"Bet_10":5,"Bet_50":25}}
	for i in rng.randi_range(4,6):
		result.ExchangeSeashells.append({"Value":50*(i+1)})
	for i in 5:
		var value:int = [300,10000,60,186,7][i]
		result.Cells.append({"Position_1":[float(i*4+1)],"Position_2":[i*4+2],"Position_3":[],"Name":"Ô %d"%i,"Type":[0,1,2,3,9][i],
			"ValuesByStage":[value,value*2,value,value,value,value]})
	return result

func state(wheel) -> Dictionary:
	var result := {}
	for name in Shells.FIELDS:
		result[name] = wheel.get(name)
	return result

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 50072
	var rewards := 0
	expect(Shells.item_name({},746),Shells.script_item_name({},746),"item name")
	expect(Shells.item_name(ITEMS,745),Shells.script_item_name(ITEMS,745),"escaped name")
	for run in RUNS:
		var tested := Shells.new()
		var plain := Shells.new()
		plain.mirror = null
		var table := config(rng)
		for step in STEPS:
			match rng.randi_range(0,9):
				0,1,2,3:
					var data := {"kind":pick(rng,[0,0,1,1,1,2,3,4]),"success":rng.randi_range(0,4)>0,"first":rng.randi_range(0,1)==0,
						"storage":rng.randi_range(0,500),"stage":pick(rng,[-1,0,1,2,5,6]),"pos":rng.randi_range(-2,24),
						"bet":pick(rng,[0,2,10,50,7]),"count":pick(rng,[0,0,3,25]),"ms":pick(rng,[0,500,2000]),
						"type":pick(rng,[0,1,2,3,4]),"number":rng.randi_range(1,5000000),"item":pick(rng,[186,999]),
						"enabled":[rng.randi_range(0,1)==0,rng.randi_range(0,3)>0,rng.randi_range(0,3)>0,rng.randi_range(0,1)==0]}
					var opened := rng.randi_range(0,2)==0
					tested.receive(data,ITEMS,opened)
					plain.receive(data,ITEMS,opened)
				4,5:
					var action:int = pick(rng,[0,1,1,2,3,4])
					var amount:int = pick(rng,[2,10,50,3])
					expect(tested.request(action,amount),plain.request(action,amount),"request")
				6,7:
					var delta:float = pick(rng,[0.0,0.01,0.05,0.2,1.0])
					expect(tested.advance(delta),plain.advance(delta),"advance")
				_:
					var text := tested.reward(table,ITEMS)
					expect(text,plain.reward(table,ITEMS),"reward")
					expect(tested.stages(table,ITEMS),plain.stages(table,ITEMS),"stages")
					if text:
						rewards += 1
			expect(state(tested),state(plain),"state")
	if rewards<500:
		push_error("shells only %d rewards"%rewards)
		failures += 1
	if failures:
		print("FAIL shells %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS shells %s %d checks %d rewards"%[mode,checks,rewards])
	quit()
