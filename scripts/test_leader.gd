extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Field = preload("res://src/game/field.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var driver := Driver.new()
	var game := Field.new()
	root.add_child(game)
	driver.role_id = 9
	driver.character = {1:9,13:100,14:80,15:4,16:0,18:1,20:0}
	game.online = true
	game.alive = true
	game.hero = Vector2(100,80)
	game.local_actor = 9
	game.terrain.mask.resize(1024*1024)
	game.camera.advance(game.hero,0.001)
	game.motion.facing = 4
	game.motion.path = [Vector2(120,40)]
	game.motion.packet = {"stop":game.hero,"direction":4}
	game.posture.seated = true
	game.striking = true
	game.casting.waiting = true
	driver.revived(Proto.encode("monster_realive_data",{1:9,2:480,3:850,4:7,6:40,7:25,8:8}))
	game.apply_motion(driver.steering)
	assert(game.hero==Vector2(480,850),"Revive must place the player immediately, even beyond stop tolerance")
	assert(not game.motion.path and not game.motion.packet and not game.posture.seated)
	assert(game.motion.facing==7 and game.pad.octant==7 and not game.striking and not game.casting.waiting)
	assert(game.camera.advance(game.hero,0.001)==game.hero)
	assert(driver.character[15]==7 and driver.character[16]==40 and driver.character[18]==25 and driver.character[20]==8)
	check_entry(game,driver)
	game.free()
	driver.free()
	print("PASS leader lifecycle")
	quit()

func check_entry(game:Field,driver:Driver):
	var skill := {"StateEffectID":57,"FullDesc":"Test","Icon":"T","Name":"Buff","IsArua":false}
	var timed:Dictionary = skill.duplicate()
	timed.StateEffectID = 58
	game.spells = preload("res://src/game/spells.gd").new({"skills":{"14":skill,"15":timed}})
	game.effect_tables = {"icons":{}}
	game.tables = {"maps":{str(game.map_id):{"Name":"Region"}}}
	game.clips = {"Female-MeleeWNormalStand":{"period":100,"count":8}}
	game.visuals = {"portraits":{},"parts":{}}
	var rows := []
	var key := 100
	for slot in [1,3,0,15,10]:
		var kind:String = ["FemaleArmor","FemaleWeapon","FemaleHead","FemaleMantle","Rider"][key-100]
		game.visuals.parts[kind] = {str(key):kind}
		game.items[str(key)] = {"ResFemale":key,"ResMale":key}
		rows.append({2:key,3:slot,4:6,13:3})
		key += 1
	var effects := [{1:14,2:1000,3:-1,4:2,6:""},{1:15,2:1000,3:6000,4:2,6:""}]
	var data := {"phase":"playing","local_id":9,"vitals":{"sex":1},"name":"Player","goods":rows,"riding":true,
		"spawn":Vector2(100,120),"direction":4,"effects":effects,"now":2000,"rate":60}
	game.session(data)
	assert(game.local_actor==9 and game.hero==data.spawn and game.motion.facing==4 and game.pad.octant==4)
	assert(game.armed and game.female and game.riding and game.suit.IsRiding)
	assert(game.suit.Armor=="FemaleArmor" and game.suit.Head=="FemaleHead" and game.suit.Weapon=="FemaleWeapon")
	assert(game.suit.Rider=="Rider" and game.suit.Mantle=="FemaleMantle")
	assert(game.magic.auras[Vector2i(9,57)].time==-1 and game.magic.auras[Vector2i(9,58)].time==5.0)
	assert(game.effects.active[15].end==7000)
	game.magic.auras[Vector2i(7,22)] = {"age":1.0}
	driver.steering.clear()
	driver.revived(Proto.encode("monster_realive_data",{1:9,2:782,3:104,4:2,6:50,7:20,8:12}))
	data.now = 7100
	game.steer({"values":[50,20,12],"limits":[80,40,15],"sex":1},driver.steering,data)
	assert(not game.magic.auras.has(Vector2i(9,58)) and game.magic.auras.has(Vector2i(9,57)))
	assert(game.magic.auras[Vector2i(7,22)].age==1.0 and not game.effects.active.has(15))
	game.advance(0,{"actors":0},0)
	assert(game.state.action=="Female-MeleeWNormalStand" and game.state.facing==2)
	assert(game.state.cell_changed and game.state.map_point==Vector2(782,104))
	var bars := preload("res://src/game/role_headers.gd").make(9,{2:"A",16:50,17:80,18:20,19:40},game.hero,
		game.state,{},[],[],{"kind":"","team":"","pk":0},true)
	assert(bars.color==Color("2effb2") and bars.hp_color==Color("2eff5f") and bars.hp==62 and bars.mp==50)
	var session := {"phase":"playing","gm_auth":1,"residents":{},"npc_states":[],"gather_points":{},
		"monsters":{},"nearby":{},"bot_headers":{}}
	var radar := preload("res://src/game/radar.gd")
	var icon:Dictionary = radar.project(game.state,session,[],true,false).rows.back()
	assert(icon.sprite=="Leader Icon" and icon.width==50 and icon.name=="" and icon.offset==Vector2.ZERO)
	# CoordinateChanged publishes exact map positions even within the same cell.
	var panel := preload("res://src/ui/local_map.gd").new()
	root.add_child(panel)
	panel.layout(Vector2(1280,720))
	panel.present({"id":1,"name":"A","hero":game.state.map_point,"world":Vector2(1024,1024),"points":{}})
	var previous := panel.title.text
	game.hero = Vector2(799,119)
	game.advance(0,{"actors":0},0)
	assert(not game.state.cell_changed and game.state.map_point==Vector2(799,119))
	panel.follow(1,game.state.map_point,true)
	assert(panel.hero==game.hero and panel.title.text==previous)
	assert(radar.project(game.state,session,[],false,false).world_position=="799,119")
	session.gm_auth = 0
	assert(radar.project(game.state,session,[],false,false).world_position=="")
	panel.free()
	print("PASS exact local map and GM position within an unchanged grid cell")
	game.hero = Vector2(800.5,119.5)
	game.advance(0,{"actors":0},0)
	assert(game.state.cell_changed and game.state.map_point==Vector2(800,119))
	game.hero = Vector2(840,126)
	game.frozen = true
	game.advance(0,{"actors":0},0)
	assert(not game.state.get("cell_changed",false) and game.leader.sample==Vector2(800,119))
	game.session({"phase":"loading_region"})
	assert(game.local_actor==-1 and not game.camera.tracking and not game.magic.auras)
	game.session(data)
	assert(game.leader.observe(data.spawn) and game.camera.advance(game.hero,0)==data.spawn)

	var pulse := preload("res://src/infra/network/driver/pulse.gd").new()
	assert(pulse.sign_in("87")=="")
	assert(pulse.due(9,100) and not pulse.due(9,60099))
	var parsed = Proto.decode("scclient_heart",pulse.due(9,60100),[1,2,4])
	assert(parsed[1]==9 and parsed[2]==87 and parsed[4]==601000000)
