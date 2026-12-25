extends SceneTree


func _initialize():
	if not ClassDB.class_exists(&"KtmEnvelope"):
		push_error("missing KtmEnvelope")
		quit(1)
		return
	var codec = ClassDB.instantiate(&"KtmEnvelope")
	var spec := {"table":"abcdefg", "salt":"example", "vector":"0123456789abcdef"}
	var prefix := PackedByteArray([4, 0, 4, 5, 6])
	for size in [0, 1, 15, 16, 17, 255, 1024]:
		var plain := PackedByteArray()
		plain.resize(size)
		plain.fill(65)
		var encrypted = codec.encrypt(plain, prefix, spec)
		assert(encrypted != null and encrypted.slice(0, 5) == prefix)
		assert(codec.decrypt(encrypted, spec) == plain)
		assert(codec.decrypt(encrypted.slice(0, -1), spec) == null)
	for bad in [[], [3, 1, 2, 3], [4, 1, 1, 1], [4, 0, 1, 2, 7]]:
		assert(codec.encrypt(PackedByteArray(), PackedByteArray(bad), spec) == null)
	var legacy = preload("res://src/infra/content/legacy_bundle.gd").new()
	if not ClassDB.class_exists(&"KtmResourceBlock"):
		push_error("missing KtmResourceBlock")
		quit(1)
		return
	var bundle = ClassDB.instantiate(&"KtmResourceBlock")
	var key := PackedByteArray()
	key.resize(128)
	for i in key.size():
		key[i] = i
	assert(not bundle.open(PackedByteArray(), key))
	assert(bundle.step(1) == ERR_INVALID_PARAMETER)
	for length in range(136, 180):
		var source := PackedByteArray()
		source.resize(length)
		for i in length:
			source[i] = (i * 31) & 255
		assert(legacy.open(source.duplicate(), key) and bundle.open(source, key))
		legacy.encode()
		assert(bundle.encode() and legacy.block == bundle.bytes())
		assert(bundle.step(0) == ERR_INVALID_PARAMETER)
		for i in 100:
			var state = bundle.step(3)
			assert(state == legacy.step(3) and bundle.bytes() == legacy.block)
			if state == OK:
				break
		assert(bundle.bytes() == source)
	print("PASS core envelope parity")
	if "--frozen" in OS.get_cmdline_user_args():
		var frozen = JSON.parse_string(OS.read_string_from_stdin(16384))
		assert(frozen is Dictionary and frozen.cases.size() == 10)
		for i in 4:
			var entry: Array = frozen.cases[i]
			var input := Marshalls.base64_to_raw(entry[0])
			var value = codec.decrypt(input, frozen)
			assert(value is PackedByteArray)
			var digest := HashingContext.new()
			digest.start(HashingContext.HASH_SHA256)
			if not value.is_empty():
				digest.update(value)
			assert(digest.finish().hex_encode() == entry[1])
			assert(codec.encrypt(value, input.slice(0, 1 + input[0]), frozen) == input)
			value.fill(0)
		var mask: PackedByteArray = frozen.mask.hex_decode()
		for i in range(4, 10):
			var sample: Array = frozen.cases[i]
			var cipher := Marshalls.base64_to_raw(sample[0])
			var source := Marshalls.base64_to_raw(sample[1])
			assert(bundle.open(cipher, mask) and bundle.step(8192) == OK)
			assert(bundle.bytes() == source and bundle.encode() and bundle.bytes() == cipher)
		print("PASS frozen envelopes 4 resources 6")
	quit()
