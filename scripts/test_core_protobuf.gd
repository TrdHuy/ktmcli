extends SceneTree

const Layouts = preload("res://infra/network/driver/layouts.gd")
const Checks = preload("res://tests/contracts.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const DateTicks = preload("res://infra/network/driver/date_ticks.gd")


func compare_contracts(codec, path: String):
	var samples := FileAccess.open(path, FileAccess.READ)
	var count := 0
	while samples.get_position() < samples.get_length():
		var row: Dictionary = JSON.parse_string(samples.get_line())
		var bytes: PackedByteArray = row.hex.hex_decode()
		var fields = codec.decode(bytes)
		assert(fields != null and codec.encode(fields) == bytes)
		var decoded = codec.decode_message(row.name, bytes, [])
		for tag in row.types:
			if row.types[tag] == "date":
				row.fields[tag] = int(row.fields[tag])
		if decoded == null or not Checks.equal(decoded, row.fields) or decoded != Proto.decode(row.name, bytes):
			push_error("typed decode failed at %s case %d" % [row.name, count])
			return
		if codec.encode_message(row.name, decoded) != bytes or Proto.encode(row.name, decoded) != bytes:
			push_error("typed encode failed at %s case %d" % [row.name, count])
			return
		count += 1
	print("PASS contracts ", count)


func _initialize():
	if not ClassDB.class_exists(&"KtmProtobufCodec"):
		push_error("missing KtmProtobufCodec")
		quit(1)
		return
	var codec = ClassDB.instantiate(&"KtmProtobufCodec")
	assert(codec.configure(Layouts.TYPES, Layouts.INITIAL))
	for invalid in ["120461", "080180", "0a00"]:
		assert(codec.decode_message("line_data", invalid.hex_decode(), []) == null)
	assert(codec.decode_message("line_data", "0802980601".hex_decode(), [1])[1] == 2)
	assert(codec.decode_message("line_data", "08010802".hex_decode(), [1])[1] == 2)
	assert(codec.decode_message("activity_icon_state_data", "0a020801".hex_decode(), []) == null)
	assert(codec.decode_message("role_data", "0801".hex_decode(), [1,2,12,13,14]) == null)
	assert(codec.decode_message("unknown", PackedByteArray(), []) == null)
	var values := [
		[1, "int", 0], [2, "long", -1], [3, "long", -9223372036854775807 - 1],
		[4, "uint", 0xffffffff], [5, "int", 127], [6, "int", 128],
		[7, "long", 9223372036854775807], [8, "float", -1.25], [9, "double", 0.375],
		[10, "bytes", PackedByteArray()], [16, "bytes", "Thử".to_utf8_buffer()],
		[128, "bytes", PackedByteArray([0, 1, 255])], [1, "int", 300]
	]
	var data := PackedByteArray()
	var expected := []
	for item in values:
		Proto.append_value(data, item[0], item[1], item[2], true)
		expected.append([item[0], Proto.wire_type(item[1]), item[2]])
	assert(codec.encode(expected) == data)
	assert(codec.decode(data) == expected)
	for invalid in ["00", "07", "08", "0900", "0a0301", "0b", "0c", "0d00", "0e", "0f",
			"808080801000", "08ffffffffffffffffff02", "0affffffffffffffffff01"]:
		var bytes: PackedByteArray = invalid.hex_decode()
		assert(Proto.parse(PackedStringArray(), {}, bytes) == null)
		assert(codec.decode(bytes) == null)
	var epoch := DateTicks.EPOCH
	for ticks in [0, 1, epoch, epoch - 864000000000, epoch + 36000000000, epoch - 600000000,
			epoch + 10000000, epoch - 10000, epoch + 33, DateTicks.LAST - 1, DateTicks.LAST]:
		var pair := DateTicks.to_fields(ticks)
		assert(codec.split_ticks(ticks) == pair)
		assert(codec.join_ticks(pair[0], pair[1]) == ticks)
	for pair in [[0, 15], [3, 15], [10, 6], [-1, 0], [1, -1], [9223372036854775807, 5]]:
		assert(DateTicks.from_fields({1: pair[0], 2: pair[1]}) == null)
		assert(codec.join_ticks(pair[0], pair[1]) == null)
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--contracts":
		compare_contracts(codec, args[1])
	print("PASS core protobuf parity")
	quit()
