extends SceneTree

# Monster trace diagnostics from ktmcore gameplay/quest_trace against the
# GDScript record: query parsing, player scoping, expiry, the log lines and
# repeated targets. Lines are compared without their time stamp.
const Core = preload("res://infra/network/driver/core_mode.gd")
const QuestTrace = preload("res://game/quest_trace.gd")
const RUNS := 300
const STEPS := 120
const ROLES := ["6"," 6","6\t","0","-3","+6","00000000006","2147483647","2147483648","123456789012","abc",""]

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0
var stamp := RegEx.create_from_string("^(\\[KTM\\d+\\]) [^ ]+Z ")

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("quest_trace %s: %s != %s"%[label,actual,expected])

func bare(line:String) -> String:
	return stamp.sub(line,"$1 ")

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 2580
	var lines := 0
	for run in RUNS:
		var tested := QuestTrace.new()
		var plain := QuestTrace.new()
		var now := 0
		for step in STEPS:
			now += rng.randi_range(0,8000)
			var map:int = pick(rng,[59,59,74,74,1])
			var id:int = pick(rng,[258,258,268,268,1])
			var point := Vector2(rng.randf_range(-500,500),rng.randf_range(-500,500))
			var line := ""
			var expected := ""
			var when := "now"
			var action := rng.randi_range(0,7)
			if step==0:
				action = 0
			match action:
				0:
					var args := []
					for i in rng.randi_range(0,3):
						args.append(pick(rng,["ktmMonsterTraceCase=115","ktmMonsterTraceCase=1","x=1"]) if rng.randi_range(0,2)==0
							else "ktmMonsterTraceRole="+pick(rng,ROLES))
					var search := ("?" if rng.randi_range(0,1)==0 else "")+"&".join(args)
					tested.configure(search)
					plain.script_configure(search)
					if mode!="script":
						expect(tested.mirror.role(),plain.role,"role "+search)
				1:
					var player:int = pick(rng,[0,5,6,6,6,2147483647])
					tested.player = player
					plain.player = player
				2:
					line = tested.follow(id,map,point,now)
					expected = plain.script_follow(id,map,point,now,when)
				3:
					expect(tested.watching(map,now),plain.script_watching(map,now),"watching")
				4:
					var stage:String = pick(rng,["arrived","follow"])
					line = tested.position_line(stage,id,map,point,now)
					expected = plain.script_position(stage,id,map,point,now,when)
				5:
					var code:int = pick(rng,[2057,367,1])
					line = tested.destination(code,map,point,now)
					expected = plain.script_destination(code,map,point,now,when)
				6:
					var row := {1:rng.randi_range(1,9),9:rng.randi_range(0,5000),6:rng.randi_range(-500,500),7:rng.randi_range(-500,500)}
					var code = pick(rng,[2057,367,1,null])
					if code!=null:
						row[11] = code
					var stage:String = pick(rng,["received","sprite_created","sprite_dropped"])
					line = tested.spawn(stage,row,map,now)
					expected = plain.script_spawn(stage,row,map,now,when)
				7:
					var units := {3:{11:2057},4:{11:367},5:{}}
					var selected:int = pick(rng,[-1,0,3,4,5,6])
					line = tested.target(id,map,selected,units,now)
					expected = plain.script_target(id,map,selected,units,now,when)
			if line or expected:
				lines += 1
				expect(bare(line),expected.replace(" nowZ "," "),"line")
	if lines<200:
		push_error("quest_trace produced only %d lines"%lines)
		failures += 1
	if failures:
		print("FAIL quest_trace %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS quest_trace %s %d checks %d lines"%[mode,checks,lines])
	quit()
