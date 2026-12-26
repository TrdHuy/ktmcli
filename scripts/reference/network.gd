# Gói tin, đăng nhập và phiên, so với kết quả của bản C# gốc. scripts/compare_reference.py gọi với "--<loại> <file>".
extends "../parts/suite.gd"

const KINDS := {"accounts":"compare_accounts",
	"contracts":"compare_contracts",
	"direct":"compare_direct",
	"activities":"compare_activities",
	"updates":"compare_updates",
	"vitals":"compare_vitals",
	"roster":"compare_roster",
	"dispatch":"compare_dispatch",
	"visits":"compare_visits",
	"routing":"compare_routing",
	"pulse":"compare_pulse",
	"presentation":"compare_presentation",
	"incoming":"compare_incoming",
	"history":"compare_history"}

func run():
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or not KINDS.has(args[0].trim_prefix("--")):
		push_error("Cách dùng: -- --<loại> <file>")
		quit(1)
		return
	await call(KINDS[args[0].trim_prefix("--")],args[1])

func compare_accounts(path:String):
	const Proto = preload("res://src/infra/network/proto.gd")
	const Account = preload("res://src/infra/network/account.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var expected:Array = row.fields
		var matches := false
		if row.kind=="history":
			var encoded := preload("res://src/infra/network/server_history.gd").packet(int(expected[0]),int(expected[1]),expected[2])
			matches = encoded.hex_encode()==row.hex
		elif row.kind=="request":
			var request := Proto.verify(expected[0],int(expected[1]),expected[2])
			matches = request.hex_encode()==row.hex
		else:
			var fields := Proto.new().fields(row.hex.hex_decode())
			var decoded := Account.decode(row.kind,fields)
			for index in expected.size():
				if expected[index] is float:
					expected[index] = int(expected[index])
			if row.kind=="reply":
				expected[2] = int(expected[2])
			matches = decoded.values()==expected
		cases += 1
		if not matches:
			print("FAIL account contract ",row.kind," sample ",cases)
			quit(1)
			return
	assert(Account.decode("reply",{}).mode=="1")
	assert(Account.decode("login",{1:PackedByteArray()}).is_empty())
	assert(Proto.new().fields("08ffffffffffffffffff02".hex_decode()).is_empty())
	print("PASS account contracts ",cases)
	quit()

func compare_contracts(path:String):
	const Codec = preload("res://src/infra/network/proto.gd")
	const Checks = preload("res://tests/contracts.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	var failed := 0
	assert(Codec.decode("line_data","120461".hex_decode())==null)
	assert(Codec.decode("line_data","080180".hex_decode())==null)
	assert(Codec.decode("line_data","0a00".hex_decode())==null)
	assert(Codec.decode("line_data","0802980601".hex_decode())[1]==2)
	assert(Codec.decode("line_data","08010802".hex_decode())[1]==2)
	assert(Codec.decode("activity_icon_state_data","0a020801".hex_decode())==null)
	assert(Codec.decode("role_data","0801".hex_decode(),[1,2,12,13,14])==null)
	assert(Codec.decode("unknown",PackedByteArray())==null)
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var bytes:PackedByteArray = row.hex.hex_decode()
		for tag in row.types:
			if row.types[tag]=="date":
				row.fields[tag] = int(row.fields[tag])
		var decoded = Codec.decode(row.name,bytes)
		cases += 1
		if decoded==null or not Checks.equal(decoded,row.fields) or not entity_matches(row,decoded):
			print("FAIL decode ",row.name," ",cases)
			failed += 1
		elif Codec.encode(row.name,decoded)!=bytes:
			print("FAIL encode ",row.name," ",cases)
			failed += 1
	if failed>0:
		quit(1)
		return
	print("PASS contracts ",cases)
	quit()

func entity_matches(row:Dictionary,record:Dictionary) -> bool:
	const Entity = preload("res://src/infra/network/entity.gd")
	const Checks = preload("res://tests/contracts.gd")
	var positions := []
	for point in Entity.positions(row.name,record):
		positions.append([point.x,point.y])
	if not Checks.equal(positions,row.points):
		return false
	var extra := []
	match row.name:
		"goods_data": extra = [Entity.creator(record),Entity.describe(row.name,record)]
		"skill_data": extra = [Entity.level(record),Entity.cooling(record,3000)]
		"buffer_data","client_lua_packet": extra = [Entity.describe(row.name,record)]
		"repute_info":
			var pair := Entity.reputation(record)
			extra = [pair.x,pair.y]
		"team_info":
			if Entity.members(record)!=null:
				extra = [Entity.members(record)]
	return Checks.equal(extra,row.extra)

func compare_direct(path:String):
	const Direct = preload("res://src/infra/network/direct.gd")
	const Proto = preload("res://src/infra/network/proto.gd")
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var data:PackedByteArray = row.hex.hex_decode()
		cases += 1
		if row.name=="defaults":
			preload("res://tests/member_defaults.gd").check(Proto,row,data)
		elif row.name=="fields":
			var tag := int(row.field)
			var number := int(row.integer)
			var values := [number,float(number)/8.0,row.text]
			var types := ["long","double","text"]
			var bytes := PackedByteArray()
			var size := 0
			var reader := Proto.new()
			assert(Proto.dictionary_header(tag)==row.header)
			for i in types.size():
				Proto.append_value(bytes,tag+i,types[i],values[i])
				var length := Proto.field_size(tag+i,types[i],values[i])
				size += length
				if length>0:
					var code := reader.read_number(data)
					assert(code>>3==tag+i)
					var raw = reader.read_value(data,code&7)
					assert(not reader.invalid and Proto.scalar_value(types[i],code&7,raw)==values[i])
			assert(size==row.size and reader.cursor==size and data==bytes)
		else:
			var values := PackedInt32Array(row.values)
			var padded := PackedByteArray([9,8,7])+data+PackedByteArray([6,5,4])
			var result = Direct.read(row.name,padded,3,data.size())
			assert(result!=null and result.end==row.end and result.values==values)
			assert(Direct.write(row.name,values)==data)
	preload("res://tests/member_defaults.gd").invalid_input(Proto)
	for malformed in ["2001","0a00","08ff","00","08ffffffffffffffffff02"]:
		var bytes:PackedByteArray = malformed.hex_decode()
		assert(Direct.read("use_item",bytes,0,bytes.size())==null)
	assert(Direct.read("allocate",PackedByteArray(),1,0)==null)
	assert(Direct.write("allocate",PackedInt32Array([1]))==null)
	print("PASS direct ",cases)
	quit()

func compare_activities(path:String):
	const Activity = preload("res://src/infra/network/activity.gd")
	const Sample = preload("res://tests/activity.gd")
	const Checks = preload("res://tests/contracts.gd")
	const REWARDS := "101,1|102,2|invalid|104,x|105,6,7|106,-3"
	var samples := FileAccess.open(path,FileAccess.READ)
	var cases := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var input := Sample.inputs(row,cases)
		var levels := Activity.reward_state(input.rows,row.level,[row.bits,row.next],row.id,true)
		var series := Activity.reward_state(input.rows,row.days,[row.bits],row.id,false)
		var online := Activity.online(input.online,100250,130000)
		var week := Activity.week(input.week)
		var actual := [levels.available,levels.state,series.available,series.state,online.seconds,
			online.available,online.next,online.current,online.info[1] if online.info!=null else null,
			week.available,week.info[2] if week.info!=null else null]
		actual.append_array(Activity.received(REWARDS,row.days))
		actual.append_array(Activity.received(REWARDS,row.days))
		actual.append(Activity.day_state(input.month,row.day))
		Activity.set_day(input.month,row.day,1)
		var shop := Activity.quote_price(input.tab,{2:5,12:71},input.prices)
		actual.append_array([input.month[3],shop.original,shop.price,shop.discount])
		for state in input.hints:
			actual.append(Activity.hint(state))
		actual.append_array([Activity.items(REWARDS),Activity.items(REWARDS)])
		if not Checks.equal(actual,row.values):
			print("FAIL activity ",cases," ",actual," expected ",row.values)
			quit(1)
			return
		cases += 1
	print("PASS activities ",cases)
	quit()

func compare_updates(path:String):
	check_packet_contract(path.get_base_dir())
	var driver = preload("res://src/infra/network/driver.gd").new()
	driver.role_id = 7
	driver.active = true
	driver.character = {1:7,22:8,23:4,24:0,56:{5:{2:0,3:0}}}
	driver.peers = {9:{24:0}}
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var packet := server_frame(int(row.cmd),row.body)
		for byte in packet:
			driver.ingest(PackedByteArray([byte]))
		var player:Dictionary = driver.character
		assert(player[24]==row.pic and driver.peers[9][24]==row.other)
		assert(player[22]==row.gather and player[23]==row.make and driver.drain_notices()==row.messages)
		assert(player[56].size()==1 and player[56][5][2]==row.level and player[56][5][3]==row.exp)
		count += 1
	driver.active = false
	var batch := server_frame(106,"7")+server_frame(50056,"8:9")+server_frame(50055,"7:72")
	assert(driver.ingest(batch,106)=="7".to_utf8_buffer())
	assert(driver.character[22]==8 and driver.character[23]==9 and driver.character[24]==72)
	driver.drop()
	assert(driver.character.is_empty() and driver.peers.is_empty())
	driver.free()
	print("PASS role updates ",count)
	quit()

func compare_vitals(path:String):
	const Proto = preload("res://src/infra/network/proto.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	var meters = preload("res://src/ui/meters.gd").new()
	driver.active = true
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var n := int(row.n)
		var cap := int(row.cap)
		driver.character = {1:7,5:9,9:325000000}
		var packet := server_frame(166,"")
		packet.append_array(Proto.encode("sprite_life_change_data",{1:7,2:n,3:n+1,4:n+2,5:cap,6:cap,7:cap}))
		packet.encode_u32(0,packet.size()-4)
		driver.ingest(packet+server_frame(141,row.body))
		var notices:Array = driver.drain_notices()
		assert(notices==(["Kinh nghiệm +%d"%int(row.reward)] if row.reward>0 else []))
		meters.refresh(driver.vitals())
		assert(meters.level==int(row.body.get_slice(":",1)) and meters.labels==row.labels)
		for j in 4:
			assert(absf(meters.bars[j]-row.bars[j])<0.00001)
		count += 1
	driver.drop()
	meters.refresh(driver.vitals())
	assert(not meters.connected and meters.level==1 and meters.labels==["","",""])
	driver.free()
	print("PASS role vitals ",count)
	quit()

func compare_roster(path:String):
	var driver = preload("res://src/infra/network/driver.gd").new()
	var form = preload("res://src/ui/account/form.gd").new()
	root.add_child(form)
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		assert(driver.receive_roster("1:"+row.data))
		form.display("roster",driver.choices())
		assert(form.picker.selected==row.selection and driver.role_id==row.rows[0].id)
		assert(driver.roster.size()==row.rows.size())
		for i in row.rows.size():
			var actual:Dictionary = driver.roster[i]
			var expected:Dictionary = row.rows[i]
			for key in ["id","sex","faction","name","level"]:
				assert(actual[key]==expected[key])
			assert(str(actual.deletion)==expected.deletion)
			for j in 5:
				assert(actual.gear[j]==expected.gear[j])
			form.picker.select(i)
			form.submit()
			var intent:Dictionary = form.drain()[0]
			assert(intent.op=="select" and driver.choose(intent.index) and driver.role_id==expected.id)
		assert(not driver.choose(-1) and not driver.choose(row.rows.size()))
		count += 1
	for invalid in ["-2:","0:","1:","1:bad","1:0$1$2$A$1$0$","1:1$1$2$A$bad$0$"]:
		assert(not driver.receive_roster(invalid) and driver.role_id==0)
	form.free()
	driver.free()
	print("PASS role selection ",count)
	quit()

func compare_dispatch(path:String):
	var timer := preload("res://src/infra/network/timing.gd").new()
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var now := int(row.now)
		match int(row.step):
			0: timer.enter(now)
			# Stop sets a flag which ExecuteTimer never checks.
			40: timer.restart(112,now)
			60: timer.remove(613)
			90: timer.clear()
		var actual := []
		for command in timer.INTERVAL:
			if timer.due(command,now):
				actual.append(command)
		assert(PackedInt32Array(actual)==PackedInt32Array(row.fired),str([count,actual,row.fired]))
		count+=1
	print("PASS scene timers ",count)
	quit()

func compare_visits(path:String):
	const Index = preload("res://src/game/sprite_index.gd")
	const Creation = preload("res://src/infra/network/creation.gd")
	const Fields = preload("res://src/infra/network/field_objects.gd")
	var directory:Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path.get_base_dir().path_join("directory.json")))
	assert(PackedInt32Array(directory.names)==PackedInt32Array(Creation.NameResult.values()))
	assert(PackedInt32Array(directory.bases)==PackedInt32Array(Index.Base.values()))
	assert(Fields.POINT_BASE==Index.Base.GATHER and Fields.AREA_BASE==Index.Base.AREA)
	var hosts = preload("res://src/infra/network/directory.gd").new()
	assert(hosts.load_list(directory.wire.hex_decode()))
	assert(hosts.last==directory.lastServer and hosts.by_id[hosts.last][5]=="Node 14")
	assert(hosts.groups.size()==4 and hosts.groups[1].rows[0].id==21)
	assert(hosts.groups[0].rows[0].id==directory.suggested and hosts.groups[0].rows[1].id==1)
	print("PASS name results and scene IDs ",directory.names.size()+directory.bases.size())
	const Visits = preload("res://src/infra/network/server_history.gd")
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var temp := "user://visits-%d.cfg"%OS.get_process_id()
	assert(not FileAccess.file_exists(temp))
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var visits := Visits.new()
		visits.path = temp
		if row.step==0:
			visits.preferences.set_value("last","history",int(row.legacy))
			visits.preferences.set_value("last","sent",bool(row.sent))
		var packet := visits.visit(row.user,int(row.id),int(row.stamp))
		assert(packet==row.hex.hex_decode(),str(count))
		assert(visits.preferences.get_value("users",row.key.sha256_text())==row.recent,str(count))
		assert(visits.preferences.get_value("users",Visits.FALLBACK.sha256_text())==row.fallback)
		assert(visits.preferences.get_value("last","id")==row.last)
		if row.step==11:
			assert(DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))==OK)
		count += 1
	print("PASS server visits ",count)
	quit()

func compare_routing(path:String):
	const Route = preload("res://src/infra/network/server_switch.gd")
	var route = Route.new()
	var config := {"game_port":1111,"cross_forwards":{"127.0.0.1:8000":2222,"127.0.0.1:65535":3333}}
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var role := int(row.role)
		assert(route.receive(row.hex.hex_decode(),role,config),str(count))
		assert(row.direct and route.pending and route.target.get("role",role)==row.selected)
		assert("base:"+route.suffix()==row.suffix)
		assert(row.remote==(not route.target.is_empty()))
		if row.remote:
			var endpoint := "%s:%d"%[row.host,row.port]
			assert(route.target.endpoint==endpoint and route.local_port(config)==config.cross_forwards[endpoint])
		else:
			assert(route.local_port(config)==1111)
		route.pending = false
		assert(row.retained==route.target.has("role"))
		count += 1
	print("PASS server routes ",count)
	quit()

func compare_pulse(path:String):
	var pulse = preload("res://src/infra/network/pulse.gd").new()
	var proto = preload("res://src/infra/network/proto.gd")
	assert("đã đầy" in pulse.sign_in("-100"))
	assert("Online" in pulse.sign_in("-2"))
	assert(pulse.sign_in("-2")==pulse.sign_in("-11006"))
	for code in ["-1","-2","-11006","-3","-10","-100","-404",""]:
		assert(not pulse.sign_in(code).is_empty())
		assert(pulse.due(5,60000).is_empty())
	assert(pulse.sign_in("42").is_empty())
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		var packet:PackedByteArray = pulse.due(5,int(row.now)) if row.playing else PackedByteArray()
		assert(row.sent==not packet.is_empty())
		if row.sent:
			var fields = proto.decode("scclient_heart",packet,[1,2,4])
			assert(fields[1]==5 and fields[2]==42 and fields[4]==int(row.now)*10000)
		count += 1
	var beat := proto.encode("scclient_heart",{1:5,3:30100})
	pulse.sync(7,beat,30000)
	assert(pulse.delta==0)
	pulse.sync(5,beat,30000)
	assert(pulse.delta==100)
	pulse.reset()
	assert(pulse.delta==0 and pulse.due(5,300000).is_empty())
	print("PASS heartbeat ",count)
	quit()

func compare_presentation(path:String):
	var file := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var trace := CaptureLoad.new()
	trace.enabled = true
	while file.get_position()<file.get_length():
		var row:Dictionary = JSON.parse_string(file.get_line())
		trace.events.clear()
		match row.phase:
			"enter":
				trace.ensure_enter()
				trace.ensure_enter()
			"portal":
				trace.portal(28,9,7,{},6)
				trace.response(28,9,int(row.attempt),int(row.code))
			"other":
				trace.begin("login")
		if row.phase!="portal" or row.code==-1:
			trace.loading(28)
			trace.mark("presentation_begin")
			trace.blocked_by("initial_window")
			trace.blocked_by("initial_window")
			trace.blocked_by("leader_sprite")
			var current := trace.active
			trace.reveal(Vector2.ZERO)
			if row.interrupted:
				trace.begin("enter_game")
			trace.rendered(current)
			trace.movement(Vector2.ONE)
			trace.finish("done")
		assert(trace.events==row.events,str([count,trace.events,row.events]))
		count += 1
	print("PASS load event order ",count)
	quit()

class CaptureLoad extends "res://src/infra/network/load_performance.gd":
	var events := []
	func write(id:int,stage:String,detail:String):
		var line := "flow=%d stage=%s"%[id,stage]
		for part in detail.split(" "):
			if part.get_slice("=",0) in ["reason","result","from","teleport","to","attempt","code"]:
				line += " "+part
		events.append(line)

func check_packet_contract(folder:String):
	const Wire = preload("res://src/infra/network/wire.gd")
	const Codec = preload("res://src/infra/network/proto.gd")
	var cases := 0
	for line in FileAccess.get_file_as_string(folder.path_join("packets.txt")).split("\n",false):
		if line.begins_with("invariants="):
			continue
		var args := line.get_slice("=",0).split("/")
		if args[2]=="0123456789ABCDEF":
			continue
		var n := args[0].to_int()
		var start := args[1].to_int()
		var key := args[2].left(2).hex_to_int()
		var data := PackedByteArray()
		for index in range(n+start+8):
			data.append((37*index+11)&255)
		var original := data.duplicate()
		preload("res://tests/social_wire.gd").mask_range(data,start,n,key)
		assert(data==line.get_slice("=",1).strip_edges().hex_decode())
		preload("res://tests/social_wire.gd").mask_range(data,start,n,key)
		assert(original==data)
		cases += 1
	assert(cases==126)
	var models := {
		"login_rep":["080112036261641a01742201782a0179",{1:1,2:"bad",3:"t",4:"x",5:"y",6:0}],
		"register_rep":["08011203626164",{1:1,2:"bad"}],
		"client_verify_siddata":["0a01741080808080081a016d",{1:"t",2:2147483648,3:"m"}],
		"server_verify_siddata":["0a017512016118012201312a0174",{1:"u",2:"a",3:1,4:"1",5:"t"}]}
	for model in models:
		var raw:PackedByteArray = models[model][0].hex_decode()
		var result = Codec.decode(model,raw)
		assert(result==models[model][1] and Codec.encode(model,result)==raw,model)
	for data in ["08011203626164a00607".hex_decode(),"ff08011203626164ff".hex_decode().slice(1,-1)]:
		assert(Codec.decode("register_rep",data)==models.register_rep[1])
	for invalid in ["","12056261","08ff"]:
		assert(Codec.new().fields(invalid.hex_decode()).is_empty())
	var missing:Dictionary = Codec.decode("login_rep","a00607".hex_decode())
	assert(missing[1]==0 and missing[2]=="" and missing[3]=="")
	var full := {1:3,2:"Tải dữ liệu — đã ngắt. ".repeat(300)}
	var compressed := Codec.encode("register_rep",full).compress(FileAccess.COMPRESSION_DEFLATE)
	var wrapped := PackedByteArray([255,255])+compressed+PackedByteArray([255])
	var part := wrapped.slice(2,-1)
	assert(compressed[0]==0x78 and Codec.decode("register_rep",Codec.unwrap(part))==full)
	# Exercise the same SDK receive path used by the registration form.
	var response := Codec.new().fields(part)
	var decoded := preload("res://src/infra/network/account.gd").decode("register",response)
	assert(decoded.code==3 and decoded.message==full[2])
	assert(Codec.encode("login_rep",{}).is_empty())
	print("PASS 126 Windows packet vectors and account fields")

func compare_history(path:String):
	var suite = preload("res://tests/session_history.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	print("PASS session history ",suite.check(path,driver,preload("res://src/game/tasks.gd").new()))
	quit()

func compare_incoming(path:String):
	var suite = preload("res://tests/dispatch.gd")
	var driver = preload("res://src/infra/network/driver.gd").new()
	print("PASS packet dispatch ",suite.check(path,driver,preload("res://tests/social_wire.gd")))
	quit()
