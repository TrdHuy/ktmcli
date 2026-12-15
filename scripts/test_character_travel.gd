extends SceneTree

const Field = preload("res://game/field.gd")
const Travel = preload("res://game/actors/character_travel.gd")
const Motion = preload("res://game/motion.gd")
const AREA := Rect2(0,0,900,800)
const ORIGIN := Vector2(0,500)
const HOME := Vector2(100,100)
const SKIN := {"Armor":"armor00","Weapon":"kongshou","Head":"helm00","Mantle":"","Rider":""}
const SIT := {"posture":8,"direction":3,"point":Vector2(102,103)}
const JUMP := {"flight":true,"direction":0,"point":Vector2(500,100),"duration":1.0}

func _init():
	call_deferred("verify")

func prime(game,action:String,direction:int):
	game.wardrobe.select(SKIN,true,direction,action)
	var job:Dictionary = game.wardrobe.take()
	assert(job.action==action and job.direction==direction)
	game.wardrobe.cache[job.key] = [[action+"1"],[action+"2"],[action+"3"],[action+"4"]]
	game.wardrobe.pending = ""

func check_travel():
	var track = Travel.new()
	var motion = Motion.new()
	motion.path = [Vector2(200,100)]
	track.receive({"posture":2},HOME,motion)
	assert(motion.walking and motion.path.size()==1)
	track.receive({"posture":3},HOME,motion)
	assert(not motion.walking and motion.path.size()==1)
	track.receive(SIT,HOME,motion)
	assert(motion.path.is_empty() and not track.seated)
	assert(track.advance(HOME,motion,0.19,false)==HOME)
	assert(track.advance(HOME,motion,0.01,false)==SIT.point and track.seated and motion.facing==3)
	track.advance(SIT.point,motion,0.3,false)
	track.advance(SIT.point,motion,1.0,true)
	assert(track.sample([[1],[2],[3],[4]])==[2])
	track.receive(SIT,SIT.point,motion)
	track.advance(SIT.point,motion,1.5,false)
	assert(track.sample([[1],[2],[3],[4]])==[4])
	track.receive({"posture":1},SIT.point,motion)
	assert(track.seated)
	for i in 8:
		var target := HOME+Vector2.RIGHT.rotated(i*PI/4)*100
		track.receive({"flight":true,"direction":2,"duration":1.0,"point":target},HOME,motion)
		assert(motion.facing==posmod(6-i,8))
		var point:Vector2 = track.advance(HOME,motion,0.5,false)
		assert(point==Vector2(Vector2i(HOME.lerp(target,0.5))) and is_equal_approx(track.lift,50.0))
		track.cancel()
		assert(not track.flying and not track.seated and track.lift==0)
	assert(not track.receive({"flight":true,"point":HOME,"duration":1.0},HOME,motion))
	track.receive(JUMP,HOME,motion)
	var halfway := Vector2(300,100)
	assert(track.advance(HOME,motion,0.5,false)==halfway)
	track.receive({"flight":true,"point":HOME,"duration":0.2},halfway,motion)
	assert(track.advance(halfway,motion,0.1,true)==Vector2(200,100))
	assert(track.advance(halfway,motion,0.1,true)==HOME and not track.flying)
	track.receive({"flight":true,"point":HOME,"duration":0.0},halfway,motion)
	assert(track.advance(halfway,motion,0.0,false)==HOME and track.lift==0)

func check_trail(game):
	var sprites = game.sprites
	game.display[12] = 0
	game.render_rate = 40
	game.apply_motion([JUMP])
	assert(game.posture.trail==null)
	game.render_rate = 41
	game.display[12] = 1
	game.apply_motion([JUMP])
	assert(game.posture.trail==null)
	game.display[12] = 0
	game.apply_motion([JUMP])
	var trail = game.posture.trail
	assert(trail!=null)
	game.render_rate = 30
	var box := [1,2,8,9,10,-11]
	var sheet := GradientTexture2D.new()
	var unit := {"trail":trail,"lift":20,"tint":Color(1,0,0,0.6),"outfit":[[0,sheet,box]]}
	sprites.state = {"origin":ORIGIN}
	sprites.sample_trail(unit,HOME+ORIGIN,true)
	box[4] = 99
	var first:Dictionary = trail.frames.front()
	assert(first.point==HOME+Vector2.UP*20 and first.layers[0][1]==Vector2(10,-11))
	assert(first.layers[0][0]==sheet)
	game.step(0.05)
	sprites.sample_trail(unit,HOME,true)
	assert(trail.frames.size()==1)
	game.step(0.05)
	sprites.sample_trail(unit,HOME,true)
	assert(trail.frames.size()==2 and is_equal_approx(trail.faded(first).a,0.4))
	game.step(0.25)
	sprites.sample_trail(unit,HOME,true)
	assert(trail.frames.size()==2 and trail.frames[0].age==0.25)
	game.step(0.7)
	assert(game.posture.trail==null and trail.frames.is_empty())
	# Non-default prefab settings affect sampling and fade independently.
	var fast := Travel.Trail.new(0.05,0.5)
	assert(fast.due())
	fast.capture(HOME,Color.WHITE,[[0,sheet,box]])
	fast.advance(0.049)
	assert(not fast.due())
	fast.advance(0.001)
	assert(fast.due() and is_equal_approx(fast.faded(fast.frames[0]).a,0.9))
	fast.advance(0.45)
	assert(fast.frames.is_empty())
	fast.period = -1.0
	assert(fast.due())
	fast.advance(0.001)
	assert(fast.due())
	game.hero = HOME
	game.render_rate = 60

func check_blink(game):
	var dash := JUMP.merged({"blink":true})
	game.hero = HOME
	game.apply_motion([JUMP,dash])
	game.step(0.25)
	assert(game.hero==Vector2(200,100) and game.posture.lift==0)
	assert(game.posture.action()=="RunAttack" and game.posture.trail!=null)
	assert(game.posture.sample([[1],[2],[3],[4]])==[2])
	game.apply_motion([{"flight":true,"blink":true,"point":game.hero,"duration":0.5}])
	assert(not game.is_flying() and game.posture.trail==null)
	var data := {"monsters":{55:{6:100,7:100,8:0,9:12,13:10}},"steering":[dash.merged({"monster":55})]}
	game.creature_step(data,0.25)
	var unit:Dictionary = game.creatures[55]
	assert(unit.action=="normalrun" and unit.dash.trail!=null and unit.phase==0.25)
	assert(data.monsters[55][6]==200 and unit.point==Vector2(200,100))
	data.steering = []
	game.creature_step(data,0.75)
	assert(unit.point==JUMP.point and not unit.has("dash") and unit.action=="normalstand1")
	var knock := {"condition":{2:14,3:1.0,4:1,5:100,6:100}}
	data.steering = [knock.merged({"monster":55})]
	game.creature_step(data,0.5)
	assert(unit.point==Vector2(300,100) and unit.action=="wound" and unit.dash.trail!=null)
	game.hero = HOME
	game.apply_motion([JUMP])
	game.step(0.25)
	game.apply_motion([knock])
	game.step(0.5)
	assert(game.posture.action()=="Wound" and game.posture.lift==0 and game.hero==Vector2(150,100))
	game.step(0.5)
	game.conditions.advance(1.0)
	assert(game.hero==HOME and not game.is_flying() and not game.posture.trail)
	game.hero = HOME

func verify():
	check_travel()
	var game = Field.new()
	root.add_child(game)
	game.online = true
	game.alive = true
	game.armed = false
	game.hero = HOME
	game.speed = 20
	game.clips = {"FreeRun":{"count":8,"period":30},"FreeNormalStand":{"count":10,"period":100}}
	game.base_clips = game.clips
	game.tables = {"maps":{"6":{"Name":"Test"}}}
	game.suit = SKIN
	prime(game,"Sit",3)
	prime(game,"Jump",6)
	check_trail(game)
	check_blink(game)
	game.apply_motion([SIT])
	game.advance(0.2,{"actors":0},0)
	assert(game.is_seated() and game.hero==SIT.point and game.state.outfit==["Sit1"])
	game.advance(1.1,{"actors":0},0)
	assert(game.state.outfit==["Sit4"])
	game.riding = true
	assert(game.suit_frame(false,0).is_empty())
	game.riding = false
	game.motion.path = [Vector2(300,103)]
	game.step(0.05)
	assert(not game.is_seated() and game.hero.x>SIT.point.x)
	game.hero = HOME
	game.apply_motion([JUMP])
	assert(game.is_flying() and not game.is_seated())
	game.advance(0.1,{"actors":0},0)
	game.advance(0.1,{"actors":0},0)
	assert(game.state.outfit.is_empty() and game.state.lift==60.0)
	game.advance(0.3,{"actors":0},0)
	assert(game.state.outfit==["Jump1"] and game.hero==Vector2(300,100))
	assert(game.state.lift==150.0 and game.state.facing==6)
	game.advance(0.3,{"actors":0},0)
	assert(game.state.outfit==["Jump2"] and is_equal_approx(game.state.lift,60.0))
	game.advance(0.2,{"actors":0},0)
	assert(not game.is_flying() and game.hero==JUMP.point and game.state.lift==0)
	game.update_player({"peer":12,"spawn":HOME,"direction":0,"speed":20,"sex":0,"hp":100,"name":"Peer"})
	game.update_player({"peer":12,"gear":[0,0,0,0],"mounted":false})
	var peer:Dictionary = game.players[12]
	peer.skin = SKIN
	game.apply_motion([SIT.merged({"peer":12})])
	var row:Dictionary = game.advance_players(0.2,ORIGIN,AREA)[0]
	assert(row.parts==["Sit1"] and peer.point==SIT.point)
	peer.point = HOME
	game.apply_motion([JUMP.merged({"peer":12})])
	for i in 3:
		row = game.advance_players(0.1,ORIGIN,AREA)[0]
	assert(row.parts==["Jump1"] and row.lift>0 and row.pos==Vector2(220,400))
	assert(row.trail!=null and row.trail==peer.posture.trail)
	game.update_player({"peer":12,"hp":0})
	assert(not peer.posture.flying and peer.posture.lift==0)
	game.apply_motion([SIT])
	game.interrupt_activity()
	game.step(0.3)
	assert(not game.is_seated())
	game.apply_motion([{"flight":true,"point":HOME,"duration":1.0}])
	game.alive = false
	game.step(0.1)
	assert(not game.is_flying() and game.posture.lift==0)
	game.free()
	print("PASS character travel")
	quit()
