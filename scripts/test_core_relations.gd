extends SceneTree

# PK relations, nearby slots, closest enemies and target choice from ktmcore
# state/relations against the GDScript originals on seeded rosters.
# The slot list runs as a sequence: players move, leave and come back.
const Relations = preload("res://src/game/relations.gd")
const RelationsOld = preload("../out/baseline/game/relations.gd")
const RUNS := 60
const STEPS := 150

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("relations %s: %s != %s"%[label,actual,expected])

func allegiance(rng:RandomNumberGenerator) -> Dictionary:
	return {10:rng.randi_range(0,6),11:rng.randi_range(0,2)*rng.randi_range(0,1),6:rng.randi_range(0,2),
		8:rng.randi_range(0,2),37:rng.randi_range(1,2),51:rng.randi_range(-1,2)}

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 1712
	var factions := {"1":{"Name":"Thiếu Lâm","Elemental":1},"2":{"Name":"Nga Mi","Elemental":3}}
	for run in RUNS:
		var tested := Relations.new()
		var plain := RelationsOld.new()
		plain.mirror = null
		expect(tested.mirror!=null,mode!="script","mirror")
		var peers := {}
		var players := {}
		var hero := Vector2(1000,1000)
		for step in STEPS:
			var id := rng.randi_range(1,16)
			match rng.randi_range(0,5):
				0,1:
					var row:Dictionary = allegiance(rng)
					row.merge({1:id,2:"Người %d"%id,4:rng.randi_range(0,3),5:rng.randi_range(1,99),
						13:rng.randi_range(0,3000),14:rng.randi_range(0,3000),16:rng.randi_range(0,500),17:500,24:id})
					peers[id] = row
					if rng.randi_range(0,3):
						var same := rng.randi_range(0,3)>0
						players[id] = {"point":Vector2(rng.randf_range(0,3000),rng.randf_range(0,3000)),
							"role_record":row if same else {},"hp":rng.randi_range(0,500),"dead":rng.randi_range(0,5)==0}
				2:
					peers.erase(id)
					players.erase(id)
				3:
					hero = Vector2(rng.randf_range(0,3000),rng.randf_range(0,3000))
				4:
					if peers.has(id):
						peers[id][16] = rng.randi_range(0,500)
				_:
					if rng.randi_range(0,9)==0:
						tested.slots.clear()
						plain.slots.clear()
			var data := {"nearby":peers,"relation":allegiance(rng),"duel_id":rng.randi_range(0,20),
				"hostile":{rng.randi_range(1,16):true},"members":{rng.randi_range(1,16):true}}
			var allowed := rng.randi_range(0,5)>0
			var show := rng.randi_range(0,3)>0
			var target := rng.randi_range(0,16)
			tested.target = target
			plain.target = target
			expect(tested.refresh(data,hero,players,allowed,factions,show),
				plain.refresh(data,hero,players,allowed,factions,show),"refresh")
			expect(tested.slots,plain.slots,"slots")
			var training := rng.randi_range(0,2)==0
			var revive := rng.randi_range(0,3)==0
			expect(tested.candidate(data,players,hero,allowed,training,revive),
				plain.script_candidate(data,players,hero,allowed,training,revive),"candidate")
			expect(Relations.nearest_enemy(data,players,hero,allowed),
				RelationsOld.script_nearest_enemy(data,players,hero,allowed),"nearest")
			for other in peers:
				var challenged := rng.randi_range(0,4)==0
				var teammate := rng.randi_range(0,4)==0
				expect(Relations.classify(data.relation,peers[other],allowed,challenged,teammate),
					RelationsOld.script_classify(data.relation,peers[other],allowed,challenged,teammate),"classify")
				expect(Relations.enemy(data.relation,peers[other],allowed,challenged,teammate),
					RelationsOld.script_enemy(data.relation,peers[other],allowed,challenged,teammate),"enemy")
				expect(Relations.attackable(data,other,allowed),RelationsOld.script_attackable(data,other,allowed),"attackable")
				if players.has(other):
					expect(Relations.alive(data,other,players[other]),RelationsOld.script_alive(data,other,players[other]),"alive")
			var own := rng.randi_range(-1,3)
			var foe := rng.randi_range(-1,3)
			var kind:int = [-1,10,3][rng.randi_range(0,2)]
			expect(Relations.camp_enemy(own,foe,kind),RelationsOld.script_camp_enemy(own,foe,kind),"camp")
	if failures:
		print("FAIL relations %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS relations %s %d checks"%[mode,checks])
	quit()
