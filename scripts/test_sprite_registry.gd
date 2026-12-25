extends SceneTree

const Field = preload("res://src/game/field.gd")
const PLANT := 0x7f400000+7
const ZONE := 0x7f410000+7

func _initialize():
	verify.call_deferred()

func verify():
	var game := Field.new()
	root.add_child(game)
	game.local_actor = 17
	game.hero = Vector2(30,90)
	var peer := {"peer":17,"role_record":{1:17},"spawn":Vector2(10,15),"direction":0,"speed":1,"hp":3,"name":"A","sex":0}
	game.update_player(peer)
	assert(game.magic_points()[17]==game.hero)
	game.local_actor = 1
	var other:Dictionary = game.players[17]
	game.creatures[17] = {"point":Vector2(90,50),"conditions":game.Conditions.new()}
	other.conditions.opacity.alpha = 0.25
	game.creatures[17].conditions.opacity.alpha = 0.75
	game.magic.aura({1:17,3:99,5:-1,7:1},0,60)
	assert(game.magic_points()[17]==other.point and game.effect_opacity()[17]==0.25)
	game.fallen[17] = {"point":Vector2.ZERO,"opacity":game.creatures[17].conditions.opacity}
	var dead := {}
	assert(game.effect_opacity(dead)[17]==0.25 and dead.is_empty())
	game.fallen.clear()
	game.bot_headers[17] = peer.role_record.duplicate()
	assert(game.magic_points()[17]==other.point)
	game.bot_headers[17] = peer.role_record
	assert(game.magic_points()[17]==game.creatures[17].point and game.effect_opacity()[17]==0.75)
	game.creatures.clear()
	assert(game.magic_points()[17]==other.point and game.effect_opacity()[17]==0.25)
	game.creature_step({"monsters":{},"steering":[],"population":{"units":[
		[PLANT,23,"A",11,16,0,false,[PLANT,23,false,"gather",1]],
		[ZONE,23,"B",33,21,0,false,[ZONE,23,false,"zone",1]]
	]}},0)
	var points := game.magic_points()
	assert(points[PLANT]==Vector2(11,16) and points[ZONE]==Vector2(33,21))
	game.creature_step({"monsters":{},"steering":[],"population":{}},0)
	assert(game.magic_points()==points)
	game.creature_step({"monsters":{},"steering":[],"population":{"units":[[ZONE,23,"X",33,90,0,false,[ZONE,23,false,"zone",2]]]}},0)
	assert(not game.magic_points().has(PLANT) and game.magic_points()[ZONE]==Vector2(33,90))
	assert(points[ZONE]==Vector2(33,21))
	game.session({"phase":"loading_region"})
	assert(not game.magic_points())
	game.free()
	print("PASS scene lookup precedence, distinct field IDs, replacements and clear")
	quit()
