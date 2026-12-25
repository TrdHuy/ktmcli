extends SceneTree

# The historical command-line tool uses a different startup sequence than
# the player. Keep this replay out of exports. Only isolated test ports are used.
class Replay extends "res://src/infra/network/driver/session.gd":
	var verified_user := {}
	var village := 6

	# The CLI consumes replies synchronously, and never sends the player's
	# version report after 105. A 141 can precede 106 in the same TCP read.
	var pending := []
	var level_owner := 0
	var observed := 0

	func _process(_delta):
		pass

	func request(command:int,body:String) -> PackedByteArray:
		if command in [20,100]:
			pending.clear()
			level_owner = 0
			observed = 0
		if write_frame(Wire.encode(command,body,Time.get_ticks_msec()))!=OK:
			return []
		return await read_command(command)

	func read_command(command:int) -> PackedByteArray:
		var limit := Time.get_ticks_msec()+30000
		var idle := Time.get_ticks_msec()+20000
		while Time.get_ticks_msec()<limit:
			while not pending.is_empty():
				var frame = pending.pop_front()
				if frame[0]==command:
					return frame[1]
				if frame[0]==32767:
					return []
			await get_tree().process_frame
			var now := Time.get_ticks_msec()
			if now>=idle or not socket.poll(now):
				return []
			var bytes := socket.read()
			if bytes.is_empty():
				if socket.state!=Link.State.OPEN:
					return []
				continue
			idle = now+20000
			var packets := parser.feed(bytes)
			if parser.failed:
				return []
			for packet in packets:
				if packet[0]==141:
					var values := Wire.text(packet[1]).split(":")
					if values.size()<2:
						return []
					for i in 2:
						var field := values[i].strip_edges()
						if not field.is_valid_int() or int(field)<-2147483648 or int(field)>2147483647:
							return []
					level_owner = int(values[0])
					observed = int(values[1])
				pending.append(packet)
		return []

	func configure() -> bool:
		settings = {"sdk_port":int(OS.get_environment("KTM_JOURNEY_SDK_PORT")),
			"game_port":int(OS.get_environment("KTM_JOURNEY_GS_PORT")),
			"login_marker":"fixture","verify_marker":"fixture"}
		settings.sdk = "http://127.0.0.1:%d/"%settings.sdk_port
		return settings.sdk_port>0 and settings.game_port>0

	func open_server(verified:Dictionary) -> bool:
		verified_user = verified
		return await super.open_server(verified)

	func load_villages() -> bool:
		# The tool receives the village from its environment instead of command 40000.
		villages = [village]
		return true

	func load_snapshot(first:bool,expected:Dictionary={}) -> Dictionary:
		var payload := await request(104,"%s:%d:GodotQA:LinuxHarness"%[uid,role_id])
		var role = Proto.decode("role_data",Proto.unwrap(payload),[1,2,5,12,13,14])
		if role==null or role[1]!=role_id or role[5]<1:
			return {}
		if first:
			var synced := Wire.text(await request(105,"%d:%d"%[role_id,protocol_ms()*10000]))
			if synced.get_slice(":",0)!=str(role_id):
				return {}
		character = role
		var snapshot := {"id":role_id,"name":role[2],"level":role[5],"money":role[7],
			"map":role[12],"x":role[13],"y":role[14]}
		if not first and snapshot!=expected:
			return {}
		var reply := Wire.text(await request(106,str(role_id)))
		active = reply==str(role_id)
		return snapshot if active else {}

	func run_fixture(user:String,resume:bool) -> bool:
		var secret := OS.get_environment("KTM_FIXTURE_PASSWORD")
		if secret.is_empty() or user.length()<3:
			return false
		if OS.has_environment("KTM_JOURNEY_VILLAGE"):
			village = int(OS.get_environment("KTM_JOURNEY_VILLAGE"))
		if not resume:
			var result := await account_request("register",{"user":user,"password":secret,
				"email":"qa@example.invalid","phone":"0000000000"})
			if result.get("code")!=0:
				return false
		if not await login(user,secret) or resume==roster.is_empty():
			return false
		var nickname := "P"+user.substr(2)
		if not resume:
			var created := Wire.text(await request(102,"%s:0:0:%s:1:%d"%[identity,nickname,village]))
			if not created.begins_with("1:") or not receive_roster(created):
				return false
		var saved := await load_snapshot(true)
		if saved.get("name")!=nickname:
			return false
		if not resume:
			var target := int(OS.get_environment("KTM_JOURNEY_EXPECT_LEVEL")) if OS.has_environment("KTM_JOURNEY_EXPECT_LEVEL") else 1
			if saved.level<target:
				while level_owner!=role_id or observed<target:
					var update := await read_command(141)
					if update.is_empty():
						return false
			saved.level = target
		drop()
		await get_tree().create_timer(5).timeout
		if not await open_server(verified_user):
			return false
		for i in roster.size():
			if roster[i].id==saved.id and choose(i):
				var again := await load_snapshot(false,saved)
				return again==saved
		return false

func _initialize():
	call_deferred("execute")

func execute():
	var args := OS.get_cmdline_user_args()
	if args.size()==1 and args[0] in ["--help","-h"]:
		print("Integration [--resume TAI_KHOAN]")
		quit()
		return
	var resume := args.size()==2 and args[0]=="--resume"
	if not args.is_empty() and not resume:
		printerr("Integration [--resume TAI_KHOAN] --help")
		quit(2)
		return
	var user := args[1] if resume else OS.get_environment("KTM_JOURNEY_USER")
	if not resume and user.is_empty():
		user = "qa"+Crypto.new().generate_random_bytes(4).hex_encode()
	var session := Replay.new()
	root.add_child(session)
	var ok := await session.run_fixture(user,resume)
	session.drop()
	session.free()
	if ok:
		print("backend-journey=PASS")
	quit(0 if ok else 1)
