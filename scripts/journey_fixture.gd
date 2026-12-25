extends RefCounted

class Session extends "res://src/infra/network/driver/session.gd":
	var sdk_port:int
	var game_port:int

	func configure() -> bool:
		settings = {"sdk_port":sdk_port,"sdk":"http://127.0.0.1:%d/"%sdk_port,"game_port":game_port,
			"login_marker":"fixture","verify_marker":"fixture"}
		return true

	func connect_qa() -> bool:
		return await connect_local(settings.game_port)

static func play(tree:SceneTree,sdk:int,game:int,resume:bool):
	var user := "qa01234567"
	var password := Crypto.new().generate_random_bytes(16).hex_encode()
	for second in [false,true]:
		var session := Session.new()
		session.sdk_port = sdk
		session.game_port = game
		tree.root.add_child(session)
		if not resume and not second:
			var registration := await session.account_request("register",{"user":user,"password":password,
				"email":"qa@example.invalid","phone":"0000000000"})
			assert(registration.get("code")==0)
		assert(await session.login(user,password))
		if not resume and not second:
			assert(session.roster.is_empty() and session.villages==[6])
			assert(await session.create_role({"sex":0,"nickname":"P01234567","village":6}))
		else:
			assert(session.roster.size()==1)
		assert(session.role_id==19 and await session.enter())
		assert(session.role_name=="P01234567" and session.map_id==6 and session.spawn==Vector2(7800,3400))
		assert(session.character[7]==42 and session.character[5]==(10 if second or resume else 1))
		assert(await session.begin_play() and session.active)
		for frame in 100:
			if session.character[5]==10:
				break
			await tree.process_frame
		assert(session.character[5]==10)
		session.drop()
		session.free()
