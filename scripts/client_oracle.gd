extends RefCounted

# Synthetic fixture producer only. Replay the recorded random bytes to compare
# ciphertext exactly without invoking Windows or overwriting reference data.
const Envelope = preload("res://src/infra/network/driver/legacy_envelope.gd")
const Bundle = preload("res://src/infra/content/legacy_bundle.gd")

static func compare(spec:Dictionary) -> bool:
	if spec.get("synthetic",[]).size()!=4 or spec.cases.size()!=10:
		return false
	for i in 4:
		var expected := Marshalls.base64_to_raw(spec.cases[i][0])
		if expected.is_empty():
			return false
		var prefix := expected.slice(0,expected[0]+1)
		var source := Marshalls.base64_to_raw(spec.synthetic[i])
		if Envelope.encrypt(source,prefix,spec)!=expected:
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
