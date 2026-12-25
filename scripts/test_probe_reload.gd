extends SceneTree

const Request = preload("res://src/infra/content/resource_request.gd")
const Storage = preload("res://src/infra/content/browser_storage.gd")

# Supply the two protocol snapshots explicitly. This tests the client decoder
# and role lifecycle, not server persistence or an account service.
class Session extends "res://src/infra/network/driver/session.gd":
	var requests := []
	var sent := []
	var reconnect := false
	var rejected := 0

	func request(command:int,body:String) -> PackedByteArray:
		requests.append(command)
		match command:
			102:
				assert(not reconnect and body=="7:Guest:0:0:Test$:1:6")
				return "1:19$0$0$Test$1$0$".to_utf8_buffer()
			104:
				assert(body.begins_with("7:19:"))
				return Proto.encode("role_data",{1:20 if rejected==104 else 19,2:"Test",5:10 if reconnect else 1,
					7:42,12:6,13:7800,14:3400})
			105:
				assert(body.get_slice(":",0)=="19" and body.get_slice(":",1).is_valid_int())
				return ("20:0" if rejected==105 else "19:0").to_utf8_buffer()
			106:
				assert(body=="19")
				return ("20" if rejected==106 else "19").to_utf8_buffer()
		assert(false)
		return PackedByteArray()

	func write_frame(packet:PackedByteArray) -> Error:
		var raw := packet.duplicate()
		preload("res://tests/social_wire.gd").mask_range(raw,0,raw.size(),Wire.MASK)
		sent.append(raw.decode_u16(4))
		return OK

func _initialize():
	verify.call_deferred()

func verify():
	var args := OS.get_cmdline_user_args()
	assert(args.size()==2 and OS.get_user_data_dir().begins_with(args[1]+"/"))
	var warm := args[0]=="warm"
	var request := Request.new()
	root.add_child(request)
	const PATH := "user://content/probe.bin"
	var bytes := "cache-v1".to_utf8_buffer()
	assert((await request.read(PATH,8))==([bytes] if warm else []))
	assert(request.failed!=warm)
	assert((await request.read(PATH+".missing",8)).is_empty() and request.failed)
	if not warm:
		assert(DirAccess.make_dir_recursive_absolute("user://content")==OK)
		var file := FileAccess.open(PATH,FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		assert(await Storage.flush(self))
	request.free()
	for invalid in [0,104,105,106]:
		var session := Session.new()
		session.uid = "7"
		session.identity = "7:Guest"
		session.rejected = invalid
		session.reconnect = warm
		if warm:
			assert(session.receive_roster("1:19$0$0$Test$10$0$"))
		else:
			assert(not session.receive_roster("0:"))
			session.villages = [6]
			assert(await session.create_role({"sex":0,"nickname":" Test ","village":6}))
		assert(session.role_id==19)
		var joined := await session.enter()
		assert(joined==(invalid not in [104,105]))
		if joined:
			assert(await session.begin_play()==(invalid==0))
		assert(session.active==(invalid==0))
		var commands := [104] if invalid==104 else ([104,105] if invalid==105 else [104,105,106])
		assert(session.requests==(([] if warm else [102])+commands))
		if invalid:
			assert(session.sent.is_empty())
		else:
			assert(session.sent.slice(0,2)==[688,124])
			assert(session.role_name=="Test" and session.map_id==6 and session.spawn==Vector2(7800,3400))
			assert(session.character[5]==(10 if warm else 1) and session.character[7]==42)
		session.free()
	print("PASS reload ",args[0]," cache, roster, role, sync and play acknowledgements")
	quit()
