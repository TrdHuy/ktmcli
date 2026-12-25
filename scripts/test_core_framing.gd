extends SceneTree

const Wire = preload("res://src/infra/network/driver/wire.gd")


func compare_stream(native, stream: PackedByteArray, chunk: int, offset := 0):
	native.reset()
	var reference := Wire.new()
	reference.offset = offset
	for start in range(0, stream.size(), chunk):
		var part := stream.slice(start, start + chunk)
		assert(native.feed(part, offset) == reference.feed(part))
		assert(native.failed() == reference.failed)


func _initialize():
	if not ClassDB.class_exists(&"KtmFrameCodec"):
		push_error("missing KtmFrameCodec")
		quit(1)
		return
	var native = ClassDB.instantiate(&"KtmFrameCodec")
	# ClientBaseline/FramingTests.cs at 67914e6, then differential checks
	# against the live GDScript implementation. No sockets are opened.
	var login := "080000006400313a6f6b3a30".hex_decode()
	var play := "030000006a0031".hex_decode()
	for split in login.size():
		native.reset()
		assert(native.feed(login.slice(0, split), 0).is_empty())
		assert(native.feed(login.slice(split), 0) == [[100, login.slice(6)]])
	for chunk in [1, 2, 5, 6, 7, 19]:
		compare_stream(native, login + play, chunk)
	var shifted := play.duplicate()
	shifted.encode_u16(4, 113)
	compare_stream(native, shifted + login, 3, 7)
	for length in [0, 1, -1, 131072, 2147483647]:
		var invalid := login.duplicate()
		invalid.encode_s32(0, length)
		for chunk in [1, 4, 64]:
			compare_stream(native, login + invalid + play, chunk)
		assert(native.failed() and native.feed(play, 0).is_empty())
	compare_stream(native, login.slice(0, -1), 2)
	compare_stream(native, play, 7)
	for count in [0, 4096, 131069]:
		var frame := play.slice(0, 6)
		frame.resize(count + 6)
		frame.encode_u32(0, count + 2)
		for i in count:
			frame[i + 6] = (i * 17) & 255
		compare_stream(native, frame, 4093)
	for count in [0, 1, 32, 131060, 131061, 131072]:
		var source := PackedByteArray()
		source.resize(count + 4)
		for i in source.size():
			source[i] = i & 255
		var body := source.slice(2, -2)
		assert(native.encode(100, body, 500, Wire.MASK, 7) == Wire.payload(100, body, 500, 7))
	for command in [20, 100, 101, 106, 50079]:
		for ticks in [0, 42, 0xffffffff, 0x100000001]:
			var body := "Thử:".to_utf8_buffer()
			assert(native.encode(command, body, ticks, Wire.MASK, 7) == Wire.payload(command, body, ticks, 7))
	assert(native.configure_dispatch(PackedInt32Array(Wire.INBOUND)))
	var text := "a:b".to_utf8_buffer()
	var binary := PackedByteArray([0, 1, 255])
	for id in 65536:
		assert(native.accepts(id, text) == Wire.accepts(id, text))
		assert(native.accepts(id, binary) == Wire.accepts(id, binary))
	print("PASS core dispatch 65536 text and binary")
	print("PASS core framing parity")
	quit()
