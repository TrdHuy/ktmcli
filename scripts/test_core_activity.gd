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
	print("PASS core activity parity")
	quit()
