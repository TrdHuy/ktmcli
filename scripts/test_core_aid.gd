extends SceneTree

# Heal, revive and self buff choices from ktmcore gameplay/combat_run against
# the GDScript aid: solo and grouped parties, range and death edges, stale
# party HP, cooldowns, resource costs, weapon limits and server effect lists.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Aid = preload("res://game/aid.gd")
const Spells = preload("res://game/spells.gd")
const RUNS := 200
const STEPS := 60

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("aid %s: %s != %s"%[label,actual,expected])

func cost(value:int) -> Dictionary:
	var column := []
	for i in 100:
		column.append(value+i)
	return {"1281":{"1":[0,1,column]}}

func book(rng:RandomNumberGenerator):
	var skills := {}
	var curves := {"cheap":cost(0),"dear":cost(60),"none":{}}
	for id in [98,110,839,861,120,121,122,123]:
		skills[str(id)] = {"ID":id,"Type":[2,2,2,1][rng.randi_range(0,3)],"AttackRadius":600,
			"TargetType":{98:"ally",110:"revivable"}.get(id,["self","team","enemy"][rng.randi_range(0,2)]),
			"IsSkillNoTarget":false,"WeaponLimit":[0,0,0,12][rng.randi_range(0,3)],
			"FactionID":[0,0,5,1][rng.randi_range(0,3)],"SubID":[0,0,2][rng.randi_range(0,2)],
			"SkillCostType":rng.randi_range(0,3),"RawPropertiesConfig":["cheap","dear","none","missing"][rng.randi_range(0,3)]}
	if rng.randi_range(0,5)==0:
		skills.erase(str([98,110,121][rng.randi_range(0,2)]))
	return Spells.new({"skills":skills,"curves":curves})

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 98110
	for run in RUNS:
		var spells = book(rng)
		var tested := Aid.new()
		var plain := Aid.new()
		plain.mirror = null
		expect(tested.mirror!=null,mode!="script","mirror")
		var now := 0
		for step in STEPS:
			now += [0,999,1000,5000,10000][rng.randi_range(0,4)]
			var learned := []
			for id in [98,110,839,861,120,121,122,123]:
				if rng.randi_range(0,4):
					learned.append({2:id,3:rng.randi_range(0,3),4:rng.randi_range(0,9000),5:rng.randi_range(0,3)*1000,
						6:[0,0,254][rng.randi_range(0,2)]})
			var members := {}
			var people := {}
			for key in [9,7,6,5]:
				if rng.randi_range(0,2):
					members[key] = {"hp":rng.randi_range(0,100),"max_hp":[0,100,100][rng.randi_range(0,2)],"name":"N%d"%key}
				if key!=9 and rng.randi_range(0,3):
					people[key] = {"point":Vector2([0,499,500,599,600,700][rng.randi_range(0,5)],rng.randi_range(-2,2)),
						"hp":rng.randi_range(0,3)*20}
					if rng.randi_range(0,3)==0:
						people[key].dead = rng.randi_range(0,1)==1
			var session := {"group_id":[-1,8][rng.randi_range(0,1)],"role":9,"faction":[5,5,1][rng.randi_range(0,2)],
				"route":rng.randi_range(0,2),"now":rng.randi_range(0,9000),"learned":learned if rng.randi_range(0,9) else null,
				"members":members,"vitals":{"values":[rng.randi_range(0,100),rng.randi_range(0,100),rng.randi_range(0,100)],
				"limits":[[0,100][rng.randi_range(0,1)],100,100]},
				"auto_config":{1:{5:rng.randi_range(0,1),6:rng.randi_range(0,100),7:rng.randi_range(0,1)}} if rng.randi_range(0,9) else {}}
			if rng.randi_range(0,1):
				session.effects = [[0,[120,121,122][rng.randi_range(0,2)]]] if rng.randi_range(0,1) else null
			var effects := {}
			if rng.randi_range(0,1):
				effects[[120,121,123][rng.randi_range(0,2)]] = true
			var weapon:Dictionary = [{},{"Category":12},{"Category":13},{"Name":"x"}][rng.randi_range(0,3)]
			var ready := rng.randi_range(0,3)>0
			var enemy := rng.randi_range(0,3)==0
			var hero := Vector2.ZERO
			expect(tested.select(now,session,spells,people,hero,effects,weapon,ready,enemy),
				plain.script_select(now,session,spells,people,hero,effects,weapon,ready,enemy),"select")
			expect([tested.drain(),tested.healer_at,tested.positive_at],[plain.drain(),plain.healer_at,plain.positive_at],"state")
	if failures:
		print("FAIL aid %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS aid %s %d checks"%[mode,checks])
	quit()
