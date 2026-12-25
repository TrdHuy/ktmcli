extends RefCounted

# Only loaded by QA probes. Neither the original settings nor the vectors are exported.
const Bundle = preload("res://src/infra/content/legacy_bundle.gd")

const Envelope = preload("res://src/infra/network/driver/legacy_envelope.gd")

static func matches(sample:Array, spec:Dictionary) -> bool:
	var raw := Envelope.decrypt(Marshalls.base64_to_raw(sample[0]),spec)
	var valid:bool = not raw.is_empty() and Envelope.digest(HashingContext.HASH_SHA256,raw).hex_encode()==sample[1]
	raw.fill(0)
	return valid

static func check(payload:String) -> bool:
	var spec = JSON.parse_string(payload)
	if not spec is Dictionary or spec.cases.size()!=10:
		return false
	for i in 4:
		var row:Array = spec.cases[i]
		if not matches(row,spec):
			return false
		# Reject the same envelope paired with another synthetic digest.
		if matches([row[0],spec.cases[(i+1)%4][1]],spec):
			return false
	var mask:PackedByteArray = spec.mask.hex_decode()
	for i in range(4,10):
		var row:Array = spec.cases[i]
		var cipher := Marshalls.base64_to_raw(row[0])
		var plain := Marshalls.base64_to_raw(row[1])
		var reader := Bundle.new()
		if not reader.open(cipher.duplicate(),mask) or reader.step(8192)!=OK or reader.block!=plain:
			return false
		reader.encode()
		if reader.block!=cipher:
			return false
	return true
