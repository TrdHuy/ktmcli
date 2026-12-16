extends RefCounted

# Only loaded by QA probes. Neither the original settings nor the vectors are exported.
const Bundle = preload("res://infra/content/legacy_bundle.gd")

static func digest(algorithm:int, data:PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(algorithm)
	hash.update(data)
	return hash.finish()

static func derive(seed:PackedByteArray,salt:String) -> PackedByteArray:
	# The reference's two-iteration PasswordDeriveBytes uses an empty
	# prefix for the first block and the ASCII digit 1 for the second.
	var base := digest(HashingContext.HASH_SHA1,seed+salt.to_ascii_buffer())
	var key := digest(HashingContext.HASH_SHA1,base)
	key.append_array(digest(HashingContext.HASH_SHA1,PackedByteArray([49])+base).slice(0,12))
	seed.fill(0)
	base.fill(0)
	return key

static func matches(sample:Array, spec:Dictionary) -> bool:
	var frame := Marshalls.base64_to_raw(sample[0])
	if frame.is_empty() or frame[0]<4 or frame[0]>=8 or frame.size()<=1+frame[0]:
		return false
	var seed := PackedByteArray()
	for i in range(1,frame[0]+1):
		if frame[i]>=spec.table.length():
			return false
		seed.append(spec.table.unicode_at(frame[i]))
	var ciphertext := Marshalls.base64_to_raw(frame.slice(frame[0]+1).get_string_from_ascii())
	if ciphertext.is_empty() or ciphertext.size()%16:
		return false
	var key := derive(seed,spec.salt)
	var aes := AESContext.new()
	var status := aes.start(AESContext.MODE_CBC_DECRYPT,key,spec.vector.to_ascii_buffer())
	key.fill(0)
	if status!=OK:
		return false
	var raw := aes.update(ciphertext)
	aes.finish()
	if raw.is_empty():
		return false
	var padding := int(raw[-1])
	var valid := padding>=1 and padding<=16
	if valid:
		for i in range(1,padding+1):
			valid = valid and raw[-i]==padding
	if valid:
		raw.resize(raw.size()-padding)
		valid = digest(HashingContext.HASH_SHA256,raw).hex_encode()==sample[1]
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
