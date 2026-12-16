extends SceneTree

const Field = preload("res://game/field.gd")
const AREA := Rect2(0,0,600,600)
const OFFSET := Vector2(0,300)
const STUN := {2:6,3:1.0,4:1}
const RESUME := {2:6,3:0.0,4:0}
const SPAWN := {"peer":12,"spawn":Vector2(100,100),"direction":0,"speed":20,"sex":0,"hp":100,"name":"Peer"}

func _init():
	call_deferred("verify")

func verify():
	var game = Field.new()
	root.add_child(game)
	game.base_clips = {"FreeRun":{"count":8,"period":30},"FreeNormalStand":{"count":10,"period":100}}
	game.update_player(SPAWN)
	game.update_player({"peer":12,"gear":[0,0,0,0],"mounted":false})
	var peer:Dictionary = game.players[12]
	peer.motion.path = [Vector2(300,100)]
	game.advance_players(0.1,OFFSET,AREA)
	var before:Dictionary = game.advance_players(0.1,OFFSET,AREA)[0]
	assert(before.player=="FreeRun" and before.frame%8!=0)
	game.apply_motion([{"peer":12,"condition":STUN}])
	var held:Dictionary = game.advance_players(0.1,OFFSET,AREA)[0]
	assert(held.player==before.player and held.frame==before.frame)
	# The body stays frozen, but the camera, tint and stall information stay live.
	game.apply_motion([{"peer":12,"condition":{2:21,3:1.0,4:1}}])
	game.vendors[12] = "Market"
	held = game.advance_players(0.1,OFFSET+Vector2.RIGHT,AREA)[0]
	assert(held.frame==before.frame and held.pos==before.pos+Vector2.RIGHT)
	assert(held.stall=="Market" and held.tint==Color("149900"))
	game.apply_motion([{"peer":12,"condition":RESUME}])
	assert(game.advance_players(0.1,OFFSET,AREA)[0].player=="FreeNormalStand")
	# A composed outfit keeps the loaded parts without looking up a stand clip on stun.
	peer.pose_set = ""
	peer.skin = {"Armor":"A","Weapon":"W","Head":"H","Mantle":"","Rider":""}
	peer.glow = {"level":1}
	# None is an early exit before any part is unloaded or requested.
	for idle in ["","None"]:
		assert(not game.wardrobe.select(peer.skin,true,0,idle))
		assert(not game.wardrobe.pending and not game.wardrobe.take())
	assert(not game.wardrobe.select(peer.skin,true,-1,"NormalStand"))
	assert(not game.wardrobe.pending and not game.wardrobe.take())
	peer.motion.path = [Vector2(300,100)]
	game.advance_players(0.1,OFFSET,AREA)
	var request:Dictionary = game.wardrobe.take()
	assert(request.action=="Run")
	assert(not game.wardrobe.select(peer.skin,true,-1,"NormalStand"))
	assert(game.wardrobe.pending==request.key and not game.wardrobe.take())
	game.wardrobe.cache[request.key] = [["one"],["two"]]
	before = game.advance_players(0.1,OFFSET,AREA)[0]
	game.apply_motion([{"peer":12,"condition":STUN}])
	peer.glow = {"level":2}
	held = game.advance_players(0.1,OFFSET,AREA)[0]
	assert(held.parts==before.parts and held.glow.level==1)
	game.update_player(SPAWN)
	game.update_player({"peer":12,"gear":[0,0,0,0],"mounted":false})
	peer = game.players[12]
	assert(not peer.has("model_frame"))
	game.advance_players(0.1,OFFSET,AREA)
	before = game.advance_players(0.1,OFFSET,AREA)[0]
	game.display[6] = 1
	assert(game.advance_players(0.1,OFFSET,AREA)[0].frame==before.frame)
	game.display[6] = 0
	assert(game.advance_players(0.1,OFFSET,AREA)[0].frame==0)
	game.apply_motion([{"peer":12,"condition":STUN}])
	assert(game.advance_players(0.1,OFFSET,AREA)[0].frame==0)
	# A long update that clears stun resumes the paused coroutine once.
	# Taking age modulo a ten-frame idle would incorrectly wrap to zero.
	assert(game.advance_players(1.0,OFFSET,AREA)[0].frame==1)
	assert(game.advance_players(0.1,OFFSET,AREA)[0].frame==2)
	game.online = true
	game.alive = true
	game.armed = false
	game.clips = game.base_clips
	game.tables = {"maps":{"6":{"Name":"Test"}}}
	game.motion.path = [game.hero+Vector2(400,0)]
	game.speed = 20
	game.advance(0.1,{"actors":0},0)
	game.advance(0.1,{"actors":0},0)
	before = game.state
	assert(before.action=="FreeRun" and before.fraction>0)
	assert(before.body_frame==2)
	assert(game.sprites.leader_frame(before,game.clips.FreeRun)%8==2)
	game.apply_motion([{"condition":STUN}])
	game.motion.facing = 4
	game.advance(0.1,{"actors":0},0)
	assert(game.state.paused_model.action==before.action and game.state.paused_model.fraction==before.fraction)
	assert(game.state.paused_model.facing==before.facing and game.state.facing==4)
	assert(game.state.paused_model.body_frame==before.body_frame)
	game.apply_motion([{"condition":RESUME}])
	game.advance(0.1,{"actors":0},0)
	assert(game.state.action=="FreeNormalStand" and game.state.facing==4 and not game.state.has("paused_model"))
	game.free()
	print("PASS character pose")
	quit()
