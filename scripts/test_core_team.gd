extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Team = preload("res://infra/network/driver/team.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Frames = preload("res://tests/social_wire.gd")

class Sink extends Driver:
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

func _initialize():
	verify.call_deferred()

func verify():
	const Menu = preload("res://ui/team.gd")
	const Service = preload("res://infra/network/driver/core_team.gd")
	preload("res://tests/team_frame.gd").run(root,Menu,Service,Proto,preload("res://game/team_cards.gd"))
	preload("res://tests/team_applicants.gd").run(root,Menu,Service,Proto)
	var menu := Menu.new()
	root.add_child(menu)
	preload("res://tests/mini_team.gd").check(menu,Service.new(),Proto)
	menu.free()
	var driver := Sink.new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9,6:24,7:300,8:11,34:4,35:9}
	driver.team.id = 4
	driver.team.leader = 9
	driver.peers = {12:{34:4,35:9},17:{34:-1,35:-1}}
	Frames.team(driver,root,preload("res://ui/team.gd"))
	var local:Dictionary = driver.team.snapshot()
	assert(local.members[9].size()==9 and local.id==32 and local.leader==9)
	driver.ingest(Frames.frame(50016,"40:8:An"))
	assert(driver.team.snapshot().members==local.members)
	driver.free()
	driver = Sink.new()
	var team = driver.team
	var expected := Team.new()
	var count := 0
	for action in ["create","info","invite","request","accept","approve","decline","reject","kick","promote","leave","invalid"]:
		assert(team.packet(action,10,42)==Team.request(action,10,42))
		count += 1
	var people := []
	for i in 7:
		people.append({2:i+9,3:"Hà",4:1,8:-1,9:15,11:4,12:6,15:1,16:3,18:4,19:8,26:2})
	var roster := Proto.encode("team_info",{1:22,2:9,3:people})
	var update := Proto.encode("team_member_attributes",{1:10,2:100,3:-1,4:20,5:10,6:20,7:8,8:9})
	var attrs := PackedByteArray([10,update.size()])+update
	var original := {10:{34:2,35:9}}
	var peers := original.duplicate(true)
	for item in [
		[50016,"x"],[50016,"10:y:z"],[50016,"42:10:Hà"],[50016,"43:10:Lê"],
		[50017,"40"],[50019,"9:13:0"],[50019,"12:9:1"],[50018,roster],
		[50020,roster.compress(FileAccess.COMPRESSION_DEFLATE)],[50020,roster],
		[50027,Proto.encode("role_data_mini",people[1])],[50023,attrs],
		[50022,"10:Hà"],[50026,"10:44:8"],[50026,"9:2:1"],[50022,"9:Me"],
		[50024,Proto.encode("team_member_changed",{1:11,7:0,8:"Lê"})],
		[50024,Proto.encode("team_member_changed",{1:13,7:1,8:"An"})],
		[50021,Proto.encode("team_member_changed",{1:9,7:1,8:"Me"})],
		[50021,Proto.encode("team_member_changed",{1:9,7:0,8:"Me"})],
		[50025,""],[50027,Proto.encode("role_data_mini",{2:41})],
		[50024,Proto.encode("team_member_changed",{1:9,7:1})],
		[50023,PackedByteArray([255])],[50027,PackedByteArray([255])]]:
		var body:PackedByteArray = item[1].to_utf8_buffer() if item[1] is String else item[1]
		expected.ingest(item[0],body,9,original)
		team.ingest(item[0],body,9,peers)
		assert(original==peers and expected.snapshot()==team.snapshot(),str(count))
		assert(team.snapshot().is_empty())
		count += 1
	team.clear()
	expected.clear()
	assert(expected.snapshot()==team.snapshot())
	driver.free()
	print("PASS team driver ",ProjectSettings.get_setting("ktmcore/team","script")," ",count)
	quit()
