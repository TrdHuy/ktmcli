extends SceneTree

# Skill targets and cast preparation from ktmcore gameplay/targeting against
# the GDScript casting: monsters with drawn positions, players by relation,
# revive targets, range and chase margins, costs, cooldowns, weapon and
# school limits, stalls, allies, peers and the scene's own field writes.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Casting = preload("res://game/casting.gd")
const Spells = preload("res://game/spells.gd")
const RUNS := 150
const STEPS := 120

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("casting %s: %s != %s"%[label,actual,expected])

func cost(value:int) -> Dictionary:
	var column := []
	for i in 100:
		column.append(value+i)
	return {"1281":{"1":[0,1,column]}}

func spot(rng:RandomNumberGenerator,size:=700.0) -> Vector2:
	return Vector2(rng.randi_range(-size,size),rng.randi_range(-size,size))

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1301
	for run in RUNS:
		# Half the runs favour casts that pass every check, to reach targets and chases.
		var easy := run%2==0
		var skills := {}
		for id in [1,2,3,98,110,20,21]:
			skills[str(id)] = {"ID":id,"Type":[1,2,4,5][rng.randi_range(0,3)],
				"TargetType":{98:"ally",110:"revivable"}.get(id,["enemy","self","revivable","ally"][rng.randi_range(0,3)]),
				"IsSkillNoTarget":rng.randi_range(0,5)==0,"WeaponLimit":0 if easy else [0,0,12][rng.randi_range(0,2)],
				"FactionID":0 if easy else [0,0,2][rng.randi_range(0,2)],"SubID":[0,1][rng.randi_range(0,1)],"SkillCostType":rng.randi_range(0,2),
				"AttackRadius":rng.randi_range(0,400),"RawPropertiesConfig":["cheap","none","far"][rng.randi_range(0,2)] if easy else ["cheap","dear","none","far"][rng.randi_range(0,3)]}
		var far := cost(0)
		far["1301"] = {"1":[0,1,cost(150)["1281"]["1"][2]]}
		var spells = Spells.new({"skills":skills,"curves":{"cheap":cost(0),"dear":cost(80),"none":{},"far":far}})
		var tested := Casting.new()
		var plain := Casting.new()
		for step in STEPS:
			var monsters := {}
			var creatures := {}
			for i in rng.randi_range(0,8):
				var id := 30+rng.randi_range(0,10)
				var point := spot(rng)
				monsters[id] = {6:point.x,7:point.y,9:rng.randi_range(0,2)*50,11:5,12:[-1,1,2][rng.randi_range(0,2)],17:[0,10][int(rng.randi_range(0,7)==0)]}
				if rng.randi_range(0,2)==0:
					creatures[id] = {"point":spot(rng)}
			var players := {}
			var nearby := {}
			for i in rng.randi_range(0,4):
				var id := 10+rng.randi_range(0,5)
				players[id] = {"point":spot(rng),"hp":rng.randi_range(0,2)*40}
				if rng.randi_range(0,3)==0:
					players[id].dead = true
				if rng.randi_range(0,3):
					nearby[id] = {10:rng.randi_range(0,3),16:rng.randi_range(0,2)*30,9:rng.randi_range(0,3)}
			var learned := []
			for id in [1,2,3,98,110,20,21]:
				if rng.randi_range(0,4):
					if easy:
						learned.append({2:id,3:rng.randi_range(1,3),4:0,5:0,6:0})
					else:
						learned.append({2:id,3:rng.randi_range(0,3),4:rng.randi_range(0,9000),5:rng.randi_range(0,1)*3000,6:[0,0,100][rng.randi_range(0,2)]})
			var data := {"monsters":monsters,"nearby":nearby,"camp":rng.randi_range(0,2),"relation":{10:rng.randi_range(0,3)},
				"duel_id":[-1,10,11][rng.randi_range(0,2)],"members":{12:true} if rng.randi_range(0,1) else {}}
			var session := data.duplicate()
			session.merge({"faction":rng.randi_range(0,2),"route":rng.randi_range(0,1),"now":rng.randi_range(0,9000),
				"learned":learned if easy or rng.randi_range(0,15) else null,"has_stall":not easy and rng.randi_range(0,15)==0,
				"vitals":{"values":[100 if easy else [0,50,100][rng.randi_range(0,2)],rng.randi_range(0,100),rng.randi_range(0,100)]}})
			if easy and rng.randi_range(0,1):
				tested.waiting = false
				plain.waiting = false
			var hero := spot(rng,300)
			var allowed := rng.randi_range(0,1)==1
			match rng.randi_range(0,7):
				0:
					var code := rng.randi_range(0,17)
					expect(tested.resolve(code),plain.script_resolve(code),"resolve")
				1:
					expect(tested.closest(monsters,data.camp,hero),plain.script_closest(monsters,data.camp,hero),"closest")
				2,3:
					var skill:Dictionary = skills[str([1,2,3,98,110,20,21][rng.randi_range(0,6)])]
					var training := rng.randi_range(0,1)==1
					var find := rng.randi_range(0,2)>0
					expect(tested.choose_target(skill,data,hero,players,allowed,training,find,creatures),
						plain.script_choose_target(skill,data,hero,players,allowed,training,find,creatures),"target")
				4,5,6:
					var id:int = [1,2,3,98,110,20,21,99][rng.randi_range(0,7)]
					var weapon:Dictionary = [{},{"Category":12},{"Category":13}][rng.randi_range(0,2)]
					var peer := {}
					if rng.randi_range(0,4)==0:
						peer = {"id":[-1,10,11][rng.randi_range(0,2)],"point":spot(rng)}
					var ally:int = [-1,-1,12][rng.randi_range(0,2)]
					var again := rng.randi_range(0,1)==1
					var ignore := rng.randi_range(0,9)==0
					var direction := rng.randi_range(0,7)
					expect(tested.prepare(id,spells,weapon,session,hero,direction,again,ally,peer,ignore),
						plain.script_prepare(id,spells,weapon,session,hero,direction,again,ally,peer,ignore),"prepare")
				_:
					# The scene writes these fields directly.
					match rng.randi_range(0,4):
						0:
							tested.waiting = false
							plain.waiting = false
						1:
							var id := 30+rng.randi_range(-1,10)
							tested.selected = id
							plain.selected = id
						2:
							tested.chasing = -1
							plain.chasing = -1
						3:
							tested.reset()
							plain.script_reset()
						_:
							tested.pending = 3
							plain.pending = 3
			expect(tested.state(),plain.state(),"state")
	if failures:
		print("FAIL casting %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS casting %s %d checks"%[mode,checks])
	quit()
