extends RefCounted

# Legacy compatibility for the authorized editor. Parameters come only from
# a private local configuration. No values are distributed with the game.
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_/."
static var envelope_core := KtmEnvelope.new()

static func core() -> RefCounted:
	return envelope_core

# Profile values must be text before either implementation reads them.
static func texts(spec:Dictionary) -> bool:
	for key in ["vector","salt","table"]:
		if not spec.get(key) is String:
			return false
	return true

static func configured(spec:Dictionary) -> bool:
	return texts(spec) and core().login_configured(spec,ALPHABET)

static func random_prefix(spec:Dictionary) -> PackedByteArray:
	if not configured(spec):
		return []
	var samples := PackedByteArray()
	for i in randi_range(4,7):
		samples.append(randi_range(0,ALPHABET.length()-1))
	return prefix_from(spec,samples)

# The entropy stays in the host. samples are alphabet indices.
static func prefix_from(spec:Dictionary,samples:PackedByteArray) -> PackedByteArray:
	var made = core().login_prefix(spec,ALPHABET,samples) if texts(spec) else null
	return made if made!=null else PackedByteArray()

static func digest(algorithm:int, data:PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(algorithm)
	hash.update(data)
	return hash.finish()

static func encrypt(plain:PackedByteArray, prefix:PackedByteArray, spec:Dictionary) -> PackedByteArray:
	var made = core().login_encrypt(plain,prefix,spec,ALPHABET) if texts(spec) else null
	return made if made!=null else PackedByteArray()

static func decrypt(frame:PackedByteArray,spec:Dictionary) -> PackedByteArray:
	var made = core().login_decrypt(frame,spec,ALPHABET) if texts(spec) else null
	return made if made!=null else PackedByteArray()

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
