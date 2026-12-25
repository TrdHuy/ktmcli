extends SceneTree

const Field = preload("res://src/game/field.gd")
const Pick = preload("res://src/game/monster_pick.gd")

func _init():
	call_deferred("verify")

func begin(game,session):
	game.reached = 42
	game.objective = {"quest":42,"type":"monster","id":77}
	game.tasks.start(game.tasks.definitions,[{2:42,3:0}],[])
	game.quest_action(session,1200)
	assert(game.casting.pending==9 and game.casting.selected==101)

func verify():
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.hero = Vector2.ZERO
	game.alive = true
	game.tasks.definitions = {"42":{"TargetType":1,"TargetNum":1}}
	game.bar = [9,10]
	var unit := {6:2,7:3,9:5,11:77,12:1,17:0}
	var session := {"monsters":{101:unit,102:unit.duplicate()},"camp":2,"casts":[],"hits":[],"goods":[],
		"auto_config":preload("res://src/infra/network/driver/preferences.gd").defaults(),"gather_points":{}}
	var skill := {"IsSkillNoTarget":false,"Type":1,"WeaponLimit":0,"FactionID":0,
		"TargetType":"enemy","AttackRadius":15,"RawPropertiesConfig":"sample"}
	game.spells = preload("res://src/game/spells.gd").new({"skills":{"1":skill,"9":skill},"curves":{}})
	session.merge({"vitals":{"values":[10]},"learned":[{2:9,3:1,4:0,5:0,6:0}],
		"now":1300,"faction":1,"route":1})
	begin(game,session)
	Pick.new().choose(game,102)
	assert(game.casting.pending==-1 and game.casting.selected==102)
	begin(game,session)
	game.tasks.active[0][3] = 1
	game.quest_action(session,1400)
	assert(game.casting.pending==-1 and game.hunt.report_at==2400)
	game.interrupt_activity()
	for change in ["selected","quest","monster","dead","removed","complete","missing"]:
		begin(game,session)
		game.casting.pending = -1
		game.casting.chasing = 9
		match change:
			"selected": game.casting.selected = 102
			"quest": game.reached = 43
			"monster": unit[11] = 88
			"dead": unit[9] = 0
			"removed": session.monsters.erase(101)
			"complete": game.tasks.active[0][3] = 1
			"missing": game.tasks.active.clear()
		assert(game.cast_step(session).is_empty())
		assert(game.casting.chasing==-1 and game.casting.pending==-1)
		unit[11] = 77
		unit[9] = 5
		session.monsters = {101:unit,102:unit.duplicate()}
		game.interrupt_activity()
	begin(game,session)
	game.casting.chasing = 9
	game.casting.pending = -1
	game.motion.path = [Vector2(1,1)]
	assert(game.cast_step(session).is_empty())
	assert(game.casting.chasing==9 and game.motion.path.size()==1)
	game.queue_cast(1)
	assert(game.casting.pending==10 and game.casting.chasing==-1)
	game.clear_hunt()
	assert(game.casting.pending==10)
	game.interrupt_activity()
	game.seeking = 22
	game.objective = {"quest":42,"type":"monster","id":0}
	game.arrival(900)
	assert(game.reached==0)
	begin(game,session)
	game.casting.pending = -1
	game.casting.chasing = 9
	var packet:Dictionary = game.cast_step(session)
	assert(packet.skill==9 and packet.target==101 and not game.casting.quest)
	game.clear_hunt()
	assert(game.casting.waiting)
	game.interrupt_activity()
	game.casting.waiting = false
	begin(game,session)
	assert(game.fighting_task())
	game.casting.chasing = 9
	game.update_auto({3:{4:[9]},1:{11:[]}})
	assert(not game.fighting_task() and game.reached==42)
	assert(game.casting.chasing==-1 and game.casting.pending==-1)
	assert(game.quest_action(session,1800).is_empty() and not game.casting.quest)
	game.tasks.active[0][3] = 1
	game.quest_action(session,2000)
	assert(game.hunt.report_at==3000)
	game.interrupt_activity()
	begin(game,session)
	assert(game.fighting_task())
	game.free()
	print("PASS quest farm")
	quit()
