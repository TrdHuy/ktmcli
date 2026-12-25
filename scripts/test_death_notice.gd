extends SceneTree

# Server command 183, without the health packet that usually comes with it.
const Frames = preload("res://tests/social_wire.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")

func _initialize():
	verify.call_deferred()

func verify():
	var driver := Driver.new()
	driver.active = true
	driver.role_id = 7
	driver.character = {1:7,5:9,16:50,17:60}
	driver.peers[8] = {1:8,16:40,17:40}
	driver.bots[9] = {1:9,16:30,17:30}
	var beast := {1:11,9:20,10:20}
	driver.population.monsters[11] = beast
	driver.population.stage.live[11] = beast
	for bad in ["","x","0","12","8:1"]:
		driver.ingest(Frames.frame(183,bad.to_utf8_buffer()))
	assert(driver.character[16]==50 and driver.peers[8][16]==40 and driver.bots[9][16]==30 and beast[9]==20)
	assert(driver.steering.is_empty())
	driver.revival = {}
	driver.ingest(Frames.frame(183,"7".to_utf8_buffer())+Frames.frame(183,"8".to_utf8_buffer())
		+Frames.frame(183,"9".to_utf8_buffer())+Frames.frame(183,"11".to_utf8_buffer()))
	assert(driver.character[16]==0 and driver.character[17]==60 and driver.revival.is_empty())
	assert(driver.peers[8][16]==0 and driver.bots[9][16]==0 and beast[9]==0 and beast[10]==20)
	assert(driver.steering==[{"peer":8,"hp":0,"refresh":true},{"peer":9,"hp":0,"refresh":true}])
	assert(driver.population.changed)
	driver.free()
	print("PASS death notice")
	quit()
