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
