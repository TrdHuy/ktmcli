extends RefCounted

const SKIN := {"Armor":"armor00","Weapon":"kongshou","Head":"helm00","Mantle":"","Rider":""}
const AREA := Rect2(-500,-500,1000,1000)

static func load_pose(game,pose:String,direction:int,male:bool):
	var wardrobe = game.wardrobe
	var key:String = wardrobe.select(SKIN,male,direction,pose)
	if not key:
		var request:Dictionary = wardrobe.take()
		assert(request.action==pose and request.direction==direction)
		key = request.key
		wardrobe.cache[key] = [[pose,0],[pose,1]]
		wardrobe.poses[key] = pose
		wardrobe.pending = ""

static func run(root,Field,Spells,Session,Proto,Wire):
	var game = Field.new()
	root.add_child(game)
	var driver = Session.new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	var attack := {"CastEffectID":1,"MaleCastSound":"","FemaleCastSound":"","CastActionID":9,"FixedAttackActionCount":2}
	var magic := attack.duplicate()
	magic.CastActionID = 11
	magic.IsPhysical = false
	game.spells = Spells.new({"skills":{"42":attack,"43":magic}})
	game.online = true
	game.alive = true
	game.suit = SKIN
	game.display[5] = 0
	game.display[6] = 0
	game.display[8] = 0
	var state := {"local_id":9,"rate":60,"nearby":{11:{48:100}},"bot_headers":{12:{55:50}},
		"attack_speed":0,"cast_speed":100,"hits":[],"steering":[]}
	for id in [11,12]:
		game.update_player({"peer":id,"spawn":Vector2(100,100),"direction":0,"speed":20,"sex":id%2,"hp":100,"name":"Role"})
		game.players[id].skin = SKIN
		game.players[id].motion.path = [Vector2(200,100)]
	for id in [9,11,12]:
		var raw := {1:id,2:3,3:42 if id==11 else 43,4:199 if id==11 else 200,5:100,6:true}
		driver.ingest(Wire.frame(45010,Proto.encode("g2_c_use_skill",raw)))
	state.skill_events = driver.take_skill_events()
	state.casts = driver.take_casts()
	assert(state.skill_events.size()==3)
	game.receive_casts(state)
	var peer:Dictionary = game.players[11]
	var bot:Dictionary = game.players[12]
	assert(peer.point==Vector2(100,100) and not peer.motion.path)
	assert(bot.point==Vector2(200,100) and not bot.motion.path)
	assert(peer.combat_pose.pose=="CritAttack" and peer.combat_pose.hits==2)
	assert(bot.combat_pose.pose=="Magic" and bot.combat_pose.duration==0.4)
	assert(game.leader_action.pose=="Magic" and game.leader_action.duration==0.1)
	load_pose(game,"Magic",3,true)
	load_pose(game,"CritAttack",3,false)
	assert(game.suit_frame(false,0.0)==["Magic",0])
	var frames:Array = game.advance_players(0,Vector2.ZERO,AREA)
	assert(frames[0].parts==["CritAttack",0] and frames[1].parts==["Magic",0])
	frames = game.advance_players(0.2,Vector2.ZERO,AREA)
	assert(frames[0].parts==["CritAttack",1] and frames[1].parts==["Magic",1])
	frames = game.advance_players(0.175,Vector2.ZERO,AREA)
	assert(frames[0].parts==["CritAttack",0])
	load_pose(game,"FightStand",3,true)
	load_pose(game,"FightStand",3,false)
	frames = game.advance_players(0.325,Vector2.ZERO,AREA)
	assert(frames[0].parts==["FightStand",0] and frames[1].parts==["FightStand",0])
	peer.combat_pose.advance(9.3,true,false,false,false,3,0)
	assert(peer.combat_pose.pose=="")
	peer.combat_pose.cast(attack,false,3,0,0,true)
	assert(peer.combat_pose.pose=="")
	attack.FixedAttackActionCount = -1
	peer.combat_pose.cast(attack,false,3,100,0,false)
	assert(peer.combat_pose.pose=="NormalAttack" and peer.combat_pose.duration==0.1)
	peer.combat_pose.advance(0.1,true,false,true,false,3,0)
	assert(peer.combat_pose.pose=="")
	peer.combat_pose.advance(0.1,true,false,false,false,3,0.2)
	assert(peer.combat_pose.pose=="Wound")
	load_pose(game,"Die",3,false)
	game.update_player({"peer":11,"hp":0})
	frames = game.advance_players(0,Vector2.ZERO,AREA)
	assert(frames[0].parts==["Die",0])
	frames = game.advance_players(0.5,Vector2.ZERO,AREA)
	assert(frames[0].parts==["Die",1])
	peer.combat_pose.advance(0,true,false,false,false,3,0)
	assert(not peer.combat_pose.dead and not peer.combat_pose.pose)
	var track = peer.combat_pose
	var parts := [[0],[1],[2],[3]]
	track.cast(attack,false,3,0,0,false)
	assert(track.sample(parts,"A")==[0])
	track.advance(0.2,true,false,false,false,3,0)
	assert(track.sample(parts,"A")==[1] and track.sample(parts,"B")==[0])
	track.advance(0.2,true,false,false,false,3,0,true)
	track.advance(0.1,true,false,false,false,3,0)
	assert(track.sample(parts,"B")==[0])
	track.advance(0.2,true,false,false,false,3,0)
	assert(track.pose=="FightStand")
	check_playback(game,attack)
	check_turns(game)
	check_activation_glow(game)
	check_effects(game.magic,attack)
	driver.free()
	game.free()
	print("PASS 45010 local, peer, bot, critical repeats, spell speed, mounted stance, death and cast effects")

static func check_effects(effects,skill:Dictionary):
	effects.clear()
	var points := {11:Vector2.ONE,12:Vector2.ZERO}
	for loop in [false,true]:
		effects.clear()
		effects.cast(11,skill,0,60,false)
		effects.complete(effects.take(),{"frames":[0,1],"loop":loop,"ground":false,"image":null})
		assert(effects.overlays(points,false,0.6)[0].rect==0)
		effects.cast(11,skill,0,60,false)
		var frames:Array = effects.overlays(points,false,0.1)
		if loop:
			assert(frames.size()==1 and frames[0].rect==1)
		else:
			assert(frames.is_empty() and effects.overlays(points,false,0.1)[0].rect==0)
		effects.cast(12,skill,1,60,false)
		assert(effects.overlays(points,false,0.1).size()==2)
		effects.aura({1:11,3:1,7:0},0,60)
		assert(effects.overlays(points,false,0.1).size()==1)
		assert(not effects.overlays({},false,0.1) and not effects.auras)

static func check_playback(game,skill:Dictionary):
	var track = game.leader_action
	var frames := [[0],[1],[2],[3]]
	var point:Vector2 = game.hero
	var blink := {"flight":true,"blink":true,"point":point+Vector2(100,0),"duration":0.5}
	game.apply_motion([blink])
	assert(track.fight==10 and not track.pose)
	game.hero = game.posture.advance(point,game.motion,0.5,false)
	track.advance(0.5,true,true,false,true,0,0)
	track.advance(0,true,false,false,false,0,0)
	assert(game.hero==blink.point and track.pose=="FightStand" and track.fight==9.5)
	# Animation callbacks wait for the first usable layer. Even a late load
	# starts at frame zero, then advances by at most one frame per tick.
	track.advance(3.8,true,false,false,false,0,0)
	assert(track.sample([],"")==[] and track.sample(frames,"fight")==[0])
	track.advance(0.7,true,false,false,false,0,0)
	assert(track.sample(frames,"fight")==[1])
	for expected in [2,3,3,0]:
		track.advance(0.25,true,false,false,false,0,0)
		assert(track.sample(frames,"fight")==[expected])
	track.resume()
	track.advance(0.1,true,false,false,false,0,0)
	assert(not track.pose and track.fight>0)
	track.advance(0.1,true,true,false,false,0,0)
	track.advance(0.1,true,false,false,false,0,0)
	assert(track.pose=="FightStand")
	track.advance(3.7,true,false,false,false,0,0)
	assert(not track.pose)
	var bot:Dictionary = game.players[12]
	bot.combat_pose.reset()
	game.update_player(blink.merged({"peer":12,"dragged":true}))
	assert(bot.combat_pose.fight==0)
	game.update_player(blink.merged({"peer":12}))
	assert(bot.combat_pose.fight==10)
	bot.posture.cancel()
	bot.mounted = true
	bot.combat_pose.advance(0.5,true,false,true,false,0,0)
	assert(not bot.combat_pose.pose)
	game.wardrobe.reset()
	# Use the actual 45010 handler so the actor direction also changes.
	bot.combat_pose.remote(bot,{}, {1:12,2:2,6:false},skill)
	bot.model_frame = {"parts":["previous"]}
	game.players.erase(11)
	var shown:Array = game.advance_players(0.2,Vector2.ZERO,AREA)
	assert(shown.size()==1 and shown[0].parts==["previous"] and shown[0].mounted)
	var stale:Dictionary = game.wardrobe.take()
	assert(stale.action=="NormalAttack" and stale.direction==2)
	bot.combat_pose.remote(bot,{}, {1:12,2:2,6:true},skill)
	game.wardrobe.cache[stale.key] = [["old"]]
	game.wardrobe.pending = ""
	shown = game.advance_players(0.2,Vector2.ZERO,AREA)
	assert(shown[0].parts==["previous"])
	var current:Dictionary = game.wardrobe.take()
	assert(current.action=="CritAttack" and current.direction==2)
	game.wardrobe.cache[current.key] = [["fresh"],["late"]]
	game.wardrobe.pending = ""
	shown = game.advance_players(0.2,Vector2.ZERO,AREA)
	assert(shown[0].parts==["fresh"])
	track.cast(skill,false,6,0,0,false)
	game.leader_pose.last = {"outfit":["last"]}
	assert(game.suit_frame(false,0)==["last"])

static func check_turns(game):
	game.update_player({"peer":11,"spawn":Vector2(100,100),"direction":3,"speed":1,"sex":1,"hp":10,"name":"Peer"})
	var actor = game.players[11]
	var track = actor.combat_pose
	var frames := [[0],[1],[2],[3]]
	for pose in ["NormalAttack","CritAttack","Magic","Wound","Die"]:
		var alive:bool = pose!="Die"
		var wound := 0.8 if pose=="Wound" else 0.0
		track.reset()
		track.dead = not alive
		track.play(pose,2,0.8,2 if pose=="CritAttack" else 1)
		assert(track.sample(frames,"layer")==[0])
		track.advance(0.21,alive,false,false,false,2,wound)
		assert(track.sample(frames,"layer")==[1])
		var playback:int = track.playback
		track.advance(0.01,alive,false,false,false,4,wound)
		assert(track.facing==4 and track.pose==pose and track.sample(frames,"layer")==[0])
		assert(track.playback==playback+1 and is_equal_approx(track.elapsed,0.22))
		track.advance(0,alive,false,false,false,4,wound)
		assert(track.sample(frames,"layer")==[0] and track.playback==playback+1)
		track.advance(0,alive,false,false,false,-1,wound)
		assert(track.facing==4 and track.sample(frames,"layer")==[0] and track.playback==playback+1)
	# A broadcast can rotate the peer without starting a new attack.
	track.reset()
	track.play("Magic",3,0.7)
	actor.hp = 1
	track.remote(actor,{}, {1:11,2:6,3:5,4:100,5:100},{"CastActionID":0})
	track.advance(0,true,false,false,false,actor.motion.facing,0)
	assert(track.facing==6 and track.pose=="Magic")
	print("PASS direction changes restart the visible clip once and keep action deadlines")

static func check_activation_glow(game):
	var sheet := ImageTexture.create_from_image(Image.create(16,16,false,Image.FORMAT_RGBA8))
	var left := [0,sheet,[0,0,8,8,0,0],8]
	var right := [1,sheet,[8,0,8,8,0,0],9]
	var glow = game.stage.sprites.shine
	var style := {"threshold":20,"category":11,"star":Color.WHITE,"from":Color.RED,"to":Color.GREEN}
	var spawn := {"peer":20,"spawn":Vector2.ZERO,"direction":2,"speed":5,"sex":0,"hp":20,"name":"Peer"}
	game.update_player(spawn)
	var data := {"elapsed":0.0,"outfit":[left,right],"glow":style,
		"players":[{"id":20,"glow":style,"parts":[left,right]}]}
	glow.begin(data)
	for cycle in 3:
		data.elapsed += 0.21
		glow.begin(data)
		assert(glow.batch(20,left,Vector2.ZERO,Color.WHITE))
		assert(glow.batch(20,right,Vector2.ZERO,Color.WHITE))
		var stale = capture_layers(game,sheet)
		game.update_player(spawn)
		assert(stale.frames.is_empty() and game.stage.sprites.trail_slots.idle.size()==20)
		glow.begin(data)
		assert(glow.batch(0,right,Vector2.ZERO,Color.WHITE))
		assert(not glow.batch(20,left,Vector2.ZERO,Color.WHITE))
		assert(not glow.batch(20,right,Vector2.ZERO,Color.WHITE))
	game.update_player({"peer":20,"leave":true})
	assert(not glow.active.has(20))
	game.update_player(spawn)
	var stale = capture_layers(game,sheet)
	game.session({"phase":"loading_region"})
	assert(glow.active.is_empty() and stale.frames.is_empty())
	assert(game.stage.sprites.trail_slots.idle.size()==20)
	print("PASS renewed actor glow timers, both hands, independent leader and scene release")

static func capture_layers(game,sheet):
	var peer:Dictionary = game.players[20]
	var jump := {"flight":true,"point":Vector2(10,0),"duration":0.5}
	peer.posture.receive(jump,peer.point,peer.motion,true)
	# The previous render still holds the trail when an ID is replaced
	# or a scene closes. All eleven renderer slots must return immediately.
	var parts := []
	for layer in [0,1,5,6,7,8,9,12,13,14,16]:
		parts.append([0,sheet,[0,0,8,8,0,0],layer])
	var old = peer.posture.trail
	old.capture(peer.point,Color.WHITE,parts,game.stage.sprites.trail_slots)
	assert(old.frames[0].layers.size()==11 and game.stage.sprites.trail_slots.idle.size()==9)
	return old
