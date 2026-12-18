extends SceneTree

# Fake the two links and record their sends. Use real session code to drive
# the ticket exchange, role selection, village lookup and handoff to Entry.
class Session extends "res://infra/network/driver/session.gd":
	var scenario := ""
	var connections := 0
	var commands := []
	var notices_sent := []
	const ROLES = "1:19$0$1$An$3$0$1_2_3_4_5|23$1$2$Bình$5$9223372036854775807$_"

	func connect_qa() -> bool:
		connections += 1
		socket = Link.new()
		return scenario!="unavailable" or connections!=2

	func request(command:int,body:String) -> PackedByteArray:
		commands.append(command)
		if scenario=="stale"+str(command):
			drop()
			return []
		match command:
			20:
				assert(body=="%d:9:user:123:1:sample"%PROTOCOL)
				return ("9:u:t:x" if scenario=="ticket" else "9:u:t:1").to_utf8_buffer()
			100:
				assert(body=="9:u:t:-1:%d:1:dev7:0:0:0:0::0"%PROTOCOL)
				return ("-2" if scenario=="busy" else "42:ok").to_utf8_buffer()
			101:
				assert(body=="9:3")
				match scenario:
					"new","villages","padded","large","stale40000":return "0:".to_utf8_buffer()
					"full":return "-2".to_utf8_buffer()
					"bad":return "1:1$0$0$A$4$9223372036854775808$_".to_utf8_buffer()
					"gap":return "1:bad|2$1$0$B$1$0$_".to_utf8_buffer()
				return ROLES.to_utf8_buffer()
			40000:
				assert(body=="9:u")
				return village_body().to_utf8_buffer()
			104:
				assert(body.begins_with("9:23:dev7:"))
				return Proto.encode("role_data",{1:23,2:"Bình",12:6,13:70,14:30})
			105:
				assert(body.begins_with("23:"))
				return "23:0".to_utf8_buffer()
			106:
				assert(body=="23")
				return "23".to_utf8_buffer()
		assert(false)
		return []

	func village_body() -> String:
		match scenario:
			"villages":return "bad"
			"padded":return "4: 6"
			"large":return "2147483648"
		return "4:6"

	func send_text(command:int,_body:String) -> bool:
		notices_sent.append(command)
		return true

func _initialize():
	run.call_deferred()

func run():
	var scenarios := ["roles","new","villages","padded","large","ticket","unavailable","busy","full","bad","gap",
		"stale20","stale100","stale101","stale40000"]
	for scenario in scenarios:
		var d := Session.new()
		d.device = "dev7"
		root.add_child(d)
		d.set_process(false)
		d.scenario = scenario
		d.server_id = 3
		var opened := await d.open_server({"uid":"9","account":"user","mode":"1","ticket":"sample","timestamp":123})
		if scenario in ["new","villages","padded","large"]:
			var villages:Array = d.Creation.villages(d.village_body())
			assert(d.villages==villages and opened==not villages.is_empty())
		else:
			assert(opened==(scenario=="roles"))
		assert(d.connections==(1 if scenario in ["ticket","stale20"] else 2))
		var expected := [20]
		if scenario not in ["ticket","unavailable","stale20"]:
			expected.append(100)
			if scenario not in ["busy","stale100"]:
				expected.append(101)
				if scenario in ["new","villages","padded","large","stale40000"]:
					expected.append(40000)
		assert(d.commands==expected)
		if scenario=="roles":
			assert(d.identity=="9:u" and d.role_id==19 and d.pulse.token==42)
			assert(d.roster==d.Roster.decode(Session.ROLES) and d.roster[1].name=="Bình")
			assert(d.choose(1) and d.role_id==23)
			assert(await d.enter() and await d.begin_play())
			assert(d.commands==[20,100,101,104,105,106] and d.notices_sent==[688,124,50015])
		elif scenario=="new":
			assert(d.role_id==0 and d.villages==[4,6])
		elif scenario.begins_with("stale"):
			assert(d.roster.is_empty() and d.resume_state.is_empty() and d.identity.is_empty())
		d.free()
	print("PASS world login ",ProjectSettings.get_setting("ktmcore/entry","script")," ",scenarios.size())
	quit()
