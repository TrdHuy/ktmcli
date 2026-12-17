extends SceneTree

# The timed buff strip from ktmcore gameplay/buffs Buffs against the
# GDScript record: adds, refreshes, removals, unknown skills, permanent
# auras, visual timers, restored entries with their delayed refresh, and the
# countdown labels.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Effects = preload("res://game/effects.gd")
const RUNS := 300
const STEPS := 60
const SKILLS := {"3":{"Name":"Kim Chung","FullDesc":"Phòng thủ","ShortDesc":"","Icon":"a","IsArua":false},
	"4":{"Name":"Hào quang","FullDesc":"Tăng sát thương","ShortDesc":"","Icon":"b","IsArua":true},
	"5":{"Name":"Hồi phục","FullDesc":"Hồi máu","ShortDesc":"","Icon":"missing","IsArua":false}}
const ICONS := {"a":[1],"b":[2]}

var mode := Core.mode("gameplay")
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("effects %s: %s != %s"%[label,actual,expected])

func pick(rng:RandomNumberGenerator,values:Array):
	return values[rng.randi_range(0,values.size()-1)]

func view(effects) -> Array:
	return [effects.active.values().map(func(effect): return effect.duplicate()),effects.visuals]

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 100002
	var shown := 0
	# The strip only formats remaining time, so seconds are never negative.
	for value in [0,1,9,10,59,60,61,3599,3600,86399,86400,200000]:
		expect(Effects.clock(value),Effects.script_clock(value),"clock %d"%value)
	for run in RUNS:
		var tested := Effects.new()
		var plain := Effects.new()
		plain.mirror = null
		var now := rng.randi_range(0,100000)
		for step in STEPS:
			now += pick(rng,[0,16,100,999,1000,1001,5000,30000])
			match rng.randi_range(0,9):
				0:
					var entries = null
					if rng.randi_range(0,4):
						entries = []
						for i in rng.randi_range(0,3):
							entries.append({1:pick(rng,[3,4,5,9]),2:now-rng.randi_range(0,5000),3:pick(rng,[-1,1000,4000,60000]),
								4:rng.randi_range(1,5),5:0,6:pick(rng,["","x"])})
					tested.start(SKILLS,ICONS,entries,now)
					plain.start(SKILLS,ICONS,entries,now)
				1:
					tested.reset()
					plain.reset()
				2,3,4,5:
					var event := {1:7,2:pick(rng,[3,4,5,9]),3:pick(rng,[0,11,12]),4:now-rng.randi_range(0,3000),
						5:pick(rng,[-1,500,2000,9000,90000]),6:rng.randi_range(1,9),7:pick(rng,[0,1,1,1,2])}
					if rng.randi_range(0,1):
						event[8] = pick(rng,["","a|b"])
					tested.receive(SKILLS,ICONS,event,now)
					plain.receive(SKILLS,ICONS,event,now)
				_:
					var rows:Array = tested.visible(now)
					var expected:Array = plain.visible(now)
					expect(rows.map(func(effect): return effect.duplicate()),expected.map(func(effect): return effect.duplicate()),"visible")
					shown += rows.size()
			expect(view(tested),view(plain),"state")
	if shown<1000:
		push_error("effects showed only %d slots"%shown)
		failures += 1
	if failures:
		print("FAIL effects %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS effects %s %d checks %d shown"%[mode,checks,shown])
	quit()
