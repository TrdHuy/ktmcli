extends SceneTree

const Effects = preload("res://src/game/effects.gd")
const Codec = preload("res://src/infra/network/driver/proto.gd")

class Login extends "res://src/infra/network/driver/session.gd":
	var received := 0

	func request(command:int,_body:String) -> PackedByteArray:
		match command:
			104:
				return Proto.encode("role_data",{1:9,2:"Guest",12:6,13:11,14:14,50:received})
			105:
				return "9:0".to_utf8_buffer()
		assert(false)
		return PackedByteArray()

func _initialize():
	verify.call_deferred()

func verify():
	assert([Effects.LEVEL_UP,Effects.RANK_UP,Effects.TARGET]==[100000,100001,100002])
	# Unity's speed override is disabled. Preserve all three sources of leader speed.
	for speed in [0,11,201]:
		var driver := Login.new()
		driver.role_id = 9
		driver.received = speed
		assert(await driver.enter())
		assert(driver.character[50]==speed)
		driver.receive_motion(45019,Codec.encode("g2_c_move_speed_changed",{1:9,2:speed+1}))
		assert(driver.character[50]==speed+1)
		driver.receive_motion(413,Codec.encode("sprite_stop_move",{1:9,2:11,3:14,5:speed+2,6:4}))
		assert(driver.character[50]==speed+2)
		driver.free()
	print("PASS role speed and effect ids")
	quit()
