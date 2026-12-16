extends SceneTree

const Rounds = preload("res://infra/network/driver/rounds.gd")
const Prayer = preload("res://infra/network/driver/prayer.gd")
const Shells = preload("res://infra/network/driver/shells.gd")


func _initialize():
	if not ClassDB.class_exists(&"KtmActivityCodec"):
		push_error("missing KtmActivityCodec")
		quit(1)
		return
	var codec = ClassDB.instantiate(&"KtmActivityCodec")
	for text in ["", "-3", "0", "0:2_4", "0:3_4|6_-1", "0:1_2|", "0:1_x", "1:2_4:1:1",
			"1:2_4:5:0", "1:1_3|2_3:1:0", "1:0_1:x:1", "1:2_3:4:x", "+3"]:
		var body: PackedByteArray = text.to_utf8_buffer()
		assert(codec.rounds(body) == Rounds.decode(body))
	for text in ["", "0", "0:key:1:0:5", "0::1:1:0", "1:2:4:Thử:0:1:0", "1:x:4:y:1:0:2",
			"1:2:3:4:5:6", "2:-1", "2:0", "2:1", "3:1", "2:a"]:
		var body: PackedByteArray = text.to_utf8_buffer()
		assert(codec.prayer(body) == Prayer.decode(body))
	for kind in range(-1, 5):
		for success in [0, 1]:
			var fields := PackedStringArray([str(kind), str(success)])
			for i in 12:
				var body := ":".join(fields).to_utf8_buffer()
				assert(codec.shells(body) == Shells.read(body))
				fields.append(str(i % 3))
			fields.append("x")
			assert(codec.shells(":".join(fields).to_utf8_buffer()).is_empty())
	const Activity = preload("res://infra/network/driver/activity.gd")
	for text in ["1,1|3,4", "invalid", "1,2,3|1,x", " -8 , +3 |7,2147483648"]:
		assert(codec.items(text) == Activity.items(text))
		for index in range(-1, 3):
			assert(codec.received(text,index) == Activity.received(text,index))
	for day in range(-1,8):
		var record := {2:5,3:"1200"}
		assert(codec.day_state(record,day) == Activity.day_state(record,day))
		var changed = codec.update_day(record[3],day,1)
		Activity.set_day(record,day,1)
		assert(record[3] == changed)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--activities":
		compare_rewards(codec,args[1])
	compare_card(codec)
	compare_special(codec)
	compare_bonus(codec)
	print("PASS core activity parity")
	quit()


func compare_rewards(codec, path: String):
	const Sample = preload("res://tests/activity.gd")
	const Checks = preload("res://tests/contracts.gd")
	const REWARDS := "101,1|102,2|invalid|104,x|105,6,7|106,-3"
	var samples := FileAccess.open(path, FileAccess.READ)
	var count := 0
	while samples.get_position() < samples.get_length():
		var row: Dictionary = JSON.parse_string(samples.get_line())
		var input := Sample.inputs(row, count)
		var level = codec.reward_state(input.rows, row.level, [row.bits,row.next], row.id, true)
		var series = codec.reward_state(input.rows, row.days, [row.bits], row.id, false)
		var online = codec.online(input.online, 100250, 130000)
		var week = codec.week(input.week)
		var actual := [level.available,level.state,series.available,series.state,online.seconds,
			online.available,online.next,online.current,online.info[1] if online.info != null else null,
			week.available,week.info[2] if week.info != null else null]
		actual.append_array(codec.received(REWARDS, row.days))
		actual.append_array(codec.received(REWARDS, row.days))
		actual.append(codec.day_state(input.month, row.day))
		var recorded = codec.update_day(input.month[3], row.day, 1)
		var price = codec.quote_price(input.tab, {2:5,12:71}, input.prices)
		actual.append_array([recorded,price.original,price.price,price.discount])
		for state in input.hints:
			actual.append(codec.hint(state))
		actual.append_array([codec.items(REWARDS),codec.items(REWARDS)])
		assert(Checks.equal(actual,row.values))
		count += 1
	print("PASS activities ",count)

func compare_card(codec):
	const Monthly = preload("res://infra/network/driver/monthly.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Layouts = preload("res://infra/network/driver/layouts.gd")
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(wire.configure(Layouts.TYPES,Layouts.INITIAL))
	var original := Monthly.new()
	assert(codec.card_request("buy",0,1) == [])
	for owned in [false,true]:
		for states in ["00","10","2",""]:
			var row := {1:owned,2:2,3:states,4:28,5:{1:[{1:1,2:"a"},{1:2},{1:31}]},6:7,7:"a"}
			var body := Proto.encode("yue_ka_data",row)
			var page = wire.decode_message("yue_ka_data",body,[])
			var output = original.update(850,body,[])
			assert(codec.card_load(page) == output.rows)
			var id := 0
			for action in ["buy","claim","claim","claim","claim"]:
				var order := {"action":action,"id":id}
				assert(original.request(order,12) == codec.card_request(action,id,12))
				assert(original.request(order,12) == codec.card_request(action,id,12))
				for response in ["bad","1:x","1:5","1:0"]:
					var tips := []
					var current = original.update(851,response.to_utf8_buffer(),tips)
					var result = codec.card_reply(response)
					assert(result.is_empty() == current.is_empty())
					if result:
						assert(result[1] == current.rows)
						assert(tips == ([Monthly.ERRORS[result[0]]] if result[0]>0 else []))
				assert(original.request(order,12) == codec.card_request(action,id,12))
				var current = original.update(851,"1:0".to_utf8_buffer(),[])
				var result = codec.card_reply("1:0")
				assert(result.is_empty() == current.is_empty())
				if result:
					assert(result[1] == current.rows)
				id += 1

func compare_special(codec):
	const Special = preload("res://infra/network/driver/special_events.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Layouts = preload("res://infra/network/driver/layouts.gd")
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(wire.configure(Layouts.TYPES,Layouts.INITIAL))
	for op in ["shells","rounds","prayer","draw","standings","other"]:
		for action in range(-2,6):
			for argument in [0,1,2,3,4,20,21,50]:
				var data := {"action":action,"method":argument,"event":argument,"bet":argument}
				assert(Special.request(op,data) == codec.event_request(op,data))
	for kind in range(-1,5):
		for count in range(0,5):
			var values := []
			for i in count:
				values.append(kind)
			var body := Proto.encode("g2_c_lucky_circle",{3:values})
			var decoded = wire.decode_message("g2_c_lucky_circle",body,[3])
			var boards := []
			var tips := []
			Special.receive(50154,body,boards,tips)
			var result = codec.draw_status(decoded[3] if decoded else [])
			assert((result==0) == (not boards.is_empty()))
			assert((result>=2) == (not tips.is_empty()))

func compare_bonus(codec):
	const Bonus = preload("res://infra/network/driver/bonuses.gd")
	const Proto = preload("res://infra/network/driver/proto.gd")
	const Layouts = preload("res://infra/network/driver/layouts.gd")
	var wire = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(wire.configure(Layouts.TYPES,Layouts.INITIAL))
	for text in ["","1:5","2,1:5","1,x:4","x:4","2,0:2x","1:3x","bad","2:2:3"]:
		var page := {1:[{1:2,2:3,3:"a"},{1:4,2:5}],2:text}
		var first := {1:[{1:2,2:3},{1:4,2:5}],4:text}
		var body := Proto.encode("rechage_acitivty",{1:page,2:page,3:first,4:page})
		var data = wire.decode_message("rechage_acitivty",body,[])
		var overview := {}
		var rows := Bonus.decode(body,overview)
		var decoded = codec.bonuses(data)
		assert(decoded == [rows,overview])
		for kind in [1,27,38,39,40]:
			for error in [-1,-5,-20,-10,-30,0]:
				for flags in ["0","1,0","1,2,3","x","2,x"]:
					var before := rows.duplicate(true)
					var after := rows.duplicate(true)
					var tips := []
					var reply := "%d:%d:%s" % [error,kind,flags]
					var changed := Bonus.apply(before,reply.to_utf8_buffer(),tips)
					var result = codec.bonus_update(reply,after)
					assert(before == after and result[0] == changed)
					assert((result[1] != null) == (not tips.is_empty()))
					if tips:
						assert(result[1] == [kind,error])
