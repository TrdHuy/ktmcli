extends SceneTree

# The selling trip from ktmcore gameplay/merchant Merchant against the
# GDScript record: start and retry timing, announcements, the sale queue
# with stale snapshots, the return trip, the bag guard and stops.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Merchant = preload("res://game/merchant.gd")
const Rating = preload("res://tests/auto_inventory.gd").Rating
const RUNS := 300
const STEPS := 70
const ITEMS := {"106":{"IsEquip":true,"BindType":1,"Name":"A","stars":9},"107":{"IsEquip":true,"BindType":2,"Name":"B","stars":10},
	"108":{"IsEquip":true,"BindType":3,"Name":"C","stars":1},"109":{"IsEquip":false,"BindType":0,"Name":"D","stars":1}}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("merchant %s: %s != %s"%[label,actual,expected])

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func bag(rng:RandomNumberGenerator) -> Array:
	var rows := []
	for i in pick(rng,[20,99,100,103,104,104]):
		var row := {1:i+1,2:pick(rng,[106,106,107,108,109]),3:-1 if rng.randi_range(0,40) else 0,4:0 if rng.randi_range(0,5) else 1,9:1,11:i}
		if rng.randi_range(0,9)==0:
			row[7] = 1
		if rng.randi_range(0,3)==0:
			row[14] = {0:"1|2"}
		rows.append(row)
	return rows

func view(sale) -> Array:
	var state := {}
	for name in Merchant.FIELDS:
		state[name] = sale.get(name)
	return [state,sale.home,sale.pending.map(func(order): return [order.sell,order.owner,order.label,order.snapshot])]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 6781
	var sold := 0
	var trips := 0
	for run in RUNS:
		var tested := Merchant.new()
		var plain := Merchant.new()
		plain.mirror = null
		var goods := bag(rng)
		var now := 0
		var settings := {7:rng.randi_range(0,1)==0,8:true}
		var copy := settings.duplicate()
		var rating := Rating.new()
		for step in STEPS:
			now += pick(rng,[0,1,500,999,1000,5000,10000])
			match rng.randi_range(0,12):
				0,1:
					var role:int = pick(rng,[-1,9])
					var point := Vector2(rng.randi_range(0,9),rng.randi_range(0,9))
					expect(tested.start(now,settings,goods,55,point,role),plain.start(now,copy,goods,55,point,role),"start")
				2:
					var fight:int = pick(rng,[0,1,2])
					tested.track(now,fight)
					plain.track(now,fight)
				3:
					expect(tested.announce(now),plain.announce(now),"announce")
				4,5:
					var threshold:int = pick(rng,[4,5,6])
					tested.collect(goods,ITEMS,rating,threshold,now)
					plain.collect(goods,ITEMS,rating,threshold,now)
				6,7,8:
					var order:Dictionary = tested.tick(now,settings,goods)
					expect(order,plain.tick(now,copy,goods),"tick")
					expect(settings,copy,"settings")
					if order.has("sell"):
						sold += 1
					if order.has("back"):
						trips += 1
				9:
					# The bag changes: a sale went through or loot arrived.
					if goods and rng.randi_range(0,1):
						goods.remove_at(rng.randi_range(0,goods.size()-1))
					else:
						for row in goods:
							if rng.randi_range(0,9)==0:
								row[9] += 1
							elif rng.randi_range(0,9)==0:
								# A field the core does not model still makes a snapshot stale.
								row[13] = rng.randi_range(0,3)
				10:
					var target:Vector2 = pick(rng,[Vector2.INF,Vector2(3,4)])
					tested.aim(target)
					plain.aim(target)
				11:
					if rng.randi_range(0,9)==0:
						tested.stop()
						plain.stop()
				12:
					settings[8] = true
					copy[8] = true
			expect(view(tested),view(plain),"state")
	if sold<300 or trips<50:
		push_error("merchant sold %d and returned %d times"%[sold,trips])
		failures += 1
	if failures:
		print("FAIL merchant %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS merchant %s %d checks %d sales %d trips"%[mode,checks,sold,trips])
	quit()
