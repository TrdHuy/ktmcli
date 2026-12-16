extends RefCounted

# Legacy compatibility for the authorized editor. Parameters come only from
# a private local configuration. No values are distributed with the game.
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_/."

static func configured(spec:Dictionary) -> bool:
	for key in ["vector","salt","table"]:
		if not spec.get(key) is String or spec[key].is_empty():
			return false
	if spec.vector.length()!=16 or spec.table.length()!=65:
		return false
	for symbol in ALPHABET:
		if spec.table.find(symbol)<0:
			return false
	return true

static func random_prefix(spec:Dictionary) -> PackedByteArray:
	if not configured(spec):
		return []
	var size := randi_range(4,7)
	var prefix := PackedByteArray([size])
	for i in size:
		prefix.append(spec.table.find(ALPHABET[randi_range(0,ALPHABET.length()-1)]))
	return prefix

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

static func encrypt(plain:PackedByteArray, prefix:PackedByteArray, spec:Dictionary) -> PackedByteArray:
	if plain.is_empty() or not configured(spec) or prefix.is_empty() or prefix[0]<4 or prefix[0]>=8 or prefix.size()!=prefix[0]+1:
		return []
	var seed := PackedByteArray()
	for code in prefix.slice(1):
		if code>=spec.table.length():
			return []
		seed.append(spec.table.unicode_at(code))
	var key := derive(seed,spec.salt)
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

static func decrypt(frame:PackedByteArray,spec:Dictionary) -> PackedByteArray:
	if not configured(spec) or frame.is_empty() or frame[0]<4 or frame[0]>=8 or frame.size()<=1+frame[0]:
		return []
	var seed := PackedByteArray()
	for i in range(1,frame[0]+1):
		if frame[i]>=spec.table.length():
			return []
		seed.append(spec.table.unicode_at(frame[i]))
	var ciphertext := Marshalls.base64_to_raw(frame.slice(frame[0]+1).get_string_from_ascii())
	if ciphertext.is_empty() or ciphertext.size()%16:
		return []
	var key := derive(seed,spec.salt)
	var aes := AESContext.new()
	var status := aes.start(AESContext.MODE_CBC_DECRYPT,key,spec.vector.to_ascii_buffer())
	key.fill(0)
	if status!=OK:
		return []
	var raw := aes.update(ciphertext)
	aes.finish()
	if raw.is_empty():
		return []
	var padding := int(raw[-1])
	var valid := padding>=1 and padding<=16
	if valid:
		for i in range(1,padding+1):
			valid = valid and raw[-i]==padding
	if valid:
		raw.resize(raw.size()-padding)
		return raw
	raw.fill(0)
	return []

# The local QA profile is provisioned separately from the public build.
# Never accept parameters from a server packet or expose them in a UI snapshot.
static func local_profile() -> Dictionary:
	const PATH := "user://legacy-profile.json"
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH,FileAccess.READ)
	if file==null or file.get_length()>4096:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text())!=OK or not parser.data is Dictionary:
		return {}
	return parser.data if configured(parser.data) else {}
