extends SceneTree

# The historical command-line tool uses a different startup sequence than
# the player. Keep this replay out of exports. Only isolated test ports are used.
class Replay extends "res://infra/network/driver/session.gd":
	var verified_user := {}
	var village := 6

	func configure() -> bool:
		settings = {"sdk_port":int(OS.get_environment("KTM_JOURNEY_SDK_PORT")),
			"game_port":int(OS.get_environment("KTM_JOURNEY_GS_PORT")),
			"login_marker":"fixture","verify_marker":"fixture"}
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
			var deadline := Time.get_ticks_msec()+20000
			while character.get(5,0)<target:
				if not active or Time.get_ticks_msec()>=deadline:
					return false
				await get_tree().process_frame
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
