extends RefCounted

# Synthetic fixture producer only. Replay the recorded random bytes to compare
# ciphertext exactly without invoking Windows or overwriting reference data.
const Vectors = preload("windows_vectors.gd")
const Bundle = preload("res://infra/content/legacy_bundle.gd")

static func envelope(plain:PackedByteArray, prefix:PackedByteArray, spec:Dictionary) -> PackedByteArray:
	if prefix.is_empty() or prefix[0]<4 or prefix[0]>=8 or prefix.size()!=prefix[0]+1:
		return []
	var seed := PackedByteArray()
	for code in prefix.slice(1):
		if code>=spec.table.length():
			return []
		seed.append(spec.table.unicode_at(code))
	var key := Vectors.derive(seed,spec.salt)
	var aes := AESContext.new()
	var error := aes.start(AESContext.MODE_CBC_ENCRYPT,key,spec.vector.to_ascii_buffer())
	key.fill(0)
	if error!=OK:
		return []
	var padded := plain.duplicate()
	var padding := 16-plain.size()%16
	for i in padding:
		padded.append(padding)
	var encoded := aes.update(padded)
	aes.finish()
	padded.fill(0)
	return prefix+Marshalls.raw_to_base64(encoded).to_ascii_buffer()

static func compare(spec:Dictionary) -> bool:
	if spec.get("synthetic",[]).size()!=4 or spec.cases.size()!=10:
		return false
	for i in 4:
		var expected := Marshalls.base64_to_raw(spec.cases[i][0])
		if expected.is_empty():
			return false
		var prefix := expected.slice(0,expected[0]+1)
		var source := Marshalls.base64_to_raw(spec.synthetic[i])
		if envelope(source,prefix,spec)!=expected:
			return false
	for i in 6:
		var source := PackedByteArray()
		source.resize([136,137,140,255,256,1024][i])
		for j in source.size():
			source[j]=(j*31)&255
		var writer := Bundle.new()
		if not writer.open(source,spec.mask.hex_decode()):
			return false
		writer.encode()
		if Marshalls.raw_to_base64(writer.block)!=spec.cases[i+4][0]:
			return false
	return true
