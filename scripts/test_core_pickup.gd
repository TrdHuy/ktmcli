extends SceneTree

# Combat pickup from ktmcore gameplay/pickup Pickup against the GDScript
# record: the scan clock, attempted packs, full bags, the radius, crystal,
# equipment and other item rules, and the nearest acceptable drop.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Pickup = preload("res://game/pickup.gd")
const RUNS := 300
const STEPS := 60
const ITEMS := {"8":{"IsEquip":true},"9":{"IsEquip":false},"400":{"IsEquip":true}}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("pickup %s: %s != %s"%[label,actual,expected])

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 403
	var chosen := 0
	for run in RUNS:
		var tested := Pickup.new()
		var plain := Pickup.new()
		plain.mirror = null
		var now := rng.randi_range(0,100000)
		for step in STEPS:
			now += pick(rng,[0,1,250,499,500,501,2000,30000,60000])
			var drops := {}
			for id in rng.randi_range(0,6):
				var row := {2:id+1,3:rng.randf_range(-80,80),4:rng.randi_range(-80,80),5:pick(rng,[8,9,385,386,387,390,400,99999])}
				if rng.randi_range(0,1):
					row[10] = rng.randi_range(0,5)
				drops[id+1] = row
			var goods = null
			if rng.randi_range(0,1):
				goods = []
				for i in pick(rng,[0,50,99,100,101]):
					goods.append({3:-1 if rng.randi_range(0,30) else 0})
			var options := {1:rng.randi_range(0,5)>0,2:pick(rng,[-1,0,30,50,200]),3:rng.randi_range(0,1)==0,4:rng.randi_range(0,4),
				5:rng.randi_range(0,1)==0,6:rng.randi_range(0,4),10:rng.randi_range(0,1)==0}
			var hero := Vector2(rng.randf_range(-20,20),rng.randf_range(-20,20))
			var fighting := rng.randi_range(0,4)>0
			var idle := rng.randi_range(0,4)>0
			if rng.randi_range(0,9)==0:
				tested.refresh(now)
				plain.refresh(now)
			var result := tested.choose(now,hero,drops,ITEMS,goods,options,fighting,idle)
			expect(result,plain.choose(now,hero,drops,ITEMS,goods,options,fighting,idle),"choose")
			expect([tested.check_at,tested.reset_at,tested.attempted],[plain.check_at,plain.reset_at,plain.attempted],"state")
			for id in drops:
				expect(Pickup.accepts(drops[id],ITEMS.get(str(drops[id][5]),{}),options),
					Pickup.script_accepts(drops[id],ITEMS.get(str(drops[id][5]),{}),options),"accepts %s"%drops[id])
			expect(Pickup.full(goods),Pickup.script_full(goods),"full")
			if result>=0:
				chosen += 1
	if chosen<500:
		push_error("pickup chose only %d drops"%chosen)
		failures += 1
	if failures:
		print("FAIL pickup %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS pickup %s %d checks %d chosen"%[mode,checks,chosen])
	quit()
