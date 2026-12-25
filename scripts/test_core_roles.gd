extends SceneTree

# Server list, history, roster, creation, version report and role gate timer.
# compare: the drivers report any C++ difference as a mismatch error.
# native: the C++ result must equal the original GDScript decision.
const Directory = preload("res://src/infra/network/driver/directory.gd")
const History = preload("res://src/infra/network/driver/server_history.gd")
const Roster = preload("res://src/infra/network/driver/roster.gd")
const RosterOld = preload("../out/baseline/infra/network/driver/roster.gd")
const Creation = preload("res://src/infra/network/driver/creation.gd")
const CreationOld = preload("../out/baseline/infra/network/driver/creation.gd")
const Release = preload("res://src/infra/network/driver/client_release.gd")
const Gate = preload("res://src/infra/network/driver/role_gate.gd")
const GateOld = preload("../out/baseline/infra/network/driver/role_gate.gd")
const Proto = preload("res://src/infra/network/driver/proto.gd")

var checks := 0

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	run.call_deferred()

func run():
	check_directory()
	check_history()
	check_roster()
	check_creation()
	check_release()
	check_gate()
	print("PASS roles ","native"," ",checks)
	quit()

func check_directory():
	var rows := []
	for i in 21:
		rows.append({2:i+1,5:"Host %d"%i,7:i%4+1,8:["10.1.2.3","game.example.vn","bad host","1.2.3","[::1]","",null][i%7],9:[8111,0,65536][i%3] if i%5==4 else 8111})
	for case in [[rows,[rows[3]],6],[rows.slice(0,10),[rows[1]],11],[rows.slice(0,1),[rows[0]],1],
			[rows.slice(0,20),[rows[2],rows[4]],20],[rows,[rows[0]],-1]]:
		var servers = Directory.new()
		var plain = preload("../out/baseline/infra/network/driver/directory.gd").new()
		for list in [servers,plain]:
			assert(list.load_list(Proto.encode("buff_server_list_data_ex",{1:case[0],2:case[1],3:{2:case[2]}})))
		var expected := expected_groups(case[0],case[1],case[2])
		same(servers.last,expected[0],"last")
		same(servers.groups.size(),expected[1].size(),"groups")
		for g in servers.groups.size():
			same(servers.groups[g].title,expected[1][g][0],"title")
			same(servers.groups[g].rows.map(func(r):return r.id),expected[1][g][1],"rows")
		for id in [1,2,4,6,9,99]:
			for forwards in [{},{str(id):1200},{str(id):65536},{str(id):0},{str(id):12.5},{str(id):"1200"}]:
				var original:Dictionary = plain.script_select(id,forwards,false) if servers.by_id.has(id) else {}
				same(servers.select(id,forwards),original,"select %d"%id)
				original = plain.script_select(id,forwards,true) if servers.by_id.has(id) else {}
				same(servers.select(id,forwards,true),original,"direct %d"%id)
	var open = Directory.new()
	assert(open.load_list(Proto.encode("buff_server_list_data_ex",{1:[{2:7,5:"A",7:4,8:"10.1.2.3",9:8111}],2:[{2:7,5:"A",7:4,8:"10.1.2.3",9:8111}],3:{2:7}})))
	assert(open.select(7,{},true)=={"port":8111,"host":"10.1.2.3"})
	assert(open.select(7,{"7":1200},true)=={"port":1200,"host":""} and open.select(7,{}).has("error"))
	var empty = Directory.new()
	assert(not empty.load_list(PackedByteArray()) and empty.by_id.is_empty())

func expected_groups(rows:Array,recommended:Array,recent:int) -> Array:
	var ids := rows.map(func(r):return r[2])
	var groups := [["Máy chủ đề cử",recommended.map(func(r):return r[2])]]
	for i in range(ceili(ids.size()/10.0)-1,-1,-1):
		var first := i*10
		var end := mini(first+10,ids.size())
		groups.append(["Cụm %d - %d"%[first+1,end],ids.slice(first,end)])
	return [recent if recent in ids else -1,groups]

func check_history():
	preload("res://tests/server_history.gd").check(History,Proto)
	for previous in ["","7","7,","4,3,7,1,5","6,4,3,7,1","1,2,3,4,5,6","9,,8"]:
		for server in [7,6,1]:
			for sent in [false,true]:
				var send:bool = previous.is_empty() or not sent or previous.get_slice(",",0)!=str(server)
				same(History.choose("AB",server,previous,sent),[History.order(previous,server),send],"history")

func check_roster():
	var replies := ["1:19$0$1$An$3$0$1_2_3_4_5|23$1$2$Bình$5$9223372036854775807$_",
		"0:","-2","x","1:bad|2$1$0$B$1$0$_","1:1$0$0$A$4$9223372036854775808$_",
		"1:1$0$0$A$2147483648$0$_","1:1$0$0$A$-2147483648$0$1_2_3_4_x","1: 3$0$0$Tên có dấu$ 9$-1$1_2_3_4_5",
		"1:1$0$0$A$1$0$1_2_3|2$0$0$B$1$0$_|3$0$0$C$1$0$_|4$0$0$D$1$0$_|5$1$1$E$1$0$5_4_3_2_1"]
	for reply in replies:
		same(Roster.decode(reply),RosterOld.script_decode(reply),"roster "+reply)

func check_creation():
	for reply in ["4:6","bad","4: 6","2147483648","0:","4:6:9:x:-1"," 7 "]:
		same(Creation.villages(reply),CreationOld.script_villages(reply),"villages "+reply)
	for args in [["u",0,"An",3,4],["9",1,"  Tên có dấu  ",1,0],["x:y",1,"A$B",-1,99]]:
		same(Creation.request(args[0],args[1],args[2],args[3],args[4]),
			CreationOld.script_request(args[0],args[1],args[2],args[3],args[4]),"request")

func check_release():
	for revision in ["v12","12","","vx","v2147483648"]:
		var release = Release.new()
		release.configure(7,revision)
		for role in [0,23,-1]:
			var report:String = release.report(role)
			same(report.get_slice(":",0),str(role),"report role")
			same(report.get_slice(":",1),"-1","report flag")
			same(report.get_slice(":",2),"7","report app")
			checks += 1
			assert(report.get_slice_count(":")==4)
		for reply in ["0:7:12","1:7","1:7:12","x:1:2","1:a:b",""]:
			release.receive(reply.to_utf8_buffer())
			var fields:PackedStringArray = reply.split(":")
			var requested:bool = fields.size()==3 and fields[0].is_valid_int() and fields[0].to_int()==1
			same(release.take_warning()!="",requested,"warning "+reply)

func check_gate():
	var gate = Gate.new()
	gate.start(500)
	same(gate.check(120499),"","early")
	same(gate.check(120500),"ping","ping")
	gate.acknowledge(120502)
	same(gate.check(240500),"ping","ping again")
	same(gate.check(360500),"close","close")
	gate.start(0)
	same(gate.check(120999),"ping","edge ping")
	gate.start(0)
	same(gate.check(121000),"close","edge close")
	for step in 50:
		var now := step*7919
		var copy = GateOld.new()
		copy.start(0)
		gate = Gate.new()
		gate.start(0)
		for t in range(0,now*12,now+1):
			if t%3==0:
				gate.acknowledge(t)
				copy.received = t if copy.next_check>=0 else copy.received
			same(gate.check(t),copy.script_check(t),"gate %d"%t)
