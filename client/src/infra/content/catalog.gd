extends RefCounted
const Release = preload("release_xml.gd")
const Digest = preload("resource_digest.gd")
const Startup = preload("startup_image.gd")

# Some manifest generators prepend a UTF-8 preamble to an already
# marked document. Only strip leading marks, never data inside a field.
static func decode(body:PackedByteArray):
	if body.is_empty() or body.has(0):
		return null
	var text := body.get_string_from_utf8().lstrip("\uFEFF")
	var parser := JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary:
		return null
	return parser.data

static func valid(doc, version:int) -> bool:
	if not doc is Dictionary or doc.get("schema")!=1 or not doc.get("packs") is Dictionary:
		return false
	if not doc.get("version") is String or doc.version.is_empty():
		return false
	if not integer(doc.get("min_app")) or not integer(doc.get("max_app")):
		return false
	if version<int(doc.min_app) or version>int(doc.max_app):
		return false
	if doc.has("loading") and not Startup.valid(doc.loading):
		return false
	if not doc.packs.has_all(["actors","world"]):
		return false
	for id in doc.packs:
		var item = doc.packs[id]
		if id not in ["world","actors","outfit","intro"] or not item is Dictionary:
			return false
		if item.get("group")!=("optional" if id=="outfit" else "required"):
			return false
		var digest = item.get("sha256")
		if not Digest.valid(digest):
			return false
		if item.get("url")!=id+".zip" or not integer(item.get("size")):
			return false
		if int(item.size)<=0 or int(item.size)>67108864:
			return false
	return true

# An otherwise valid catalog can require a newer executable. Invalid
# schemas, inverted ranges and corrupt packs still use verified fallback.
static func requires_app(doc,version:int) -> bool:
	return doc is Dictionary and integer(doc.get("min_app")) and int(doc.min_app)>version and valid(doc,int(doc.min_app))

# The QA catalogs carry the resource revision as vN. Non-versioned names
# such as a local scene fixture do not define a numeric ordering.
static func update_result(previous,doc,app:int) -> int:
	if requires_app(doc,app):
		return Release.Decision.APP
	if not valid(doc,app):
		return -1
	if not valid(previous,app):
		return Release.Decision.PLAY
	var before:String = previous.version.trim_prefix("v")
	var after:String = doc.version.trim_prefix("v")
	var resources := before.is_valid_int() and after.is_valid_int() and before.to_int()<after.to_int()
	var screen:bool = doc.has("loading") and Startup.changed(previous,doc.loading)
	return Release.classify(resources,screen)

static func needs_confirmation(previous,doc:Dictionary,app:int) -> bool:
	return update_result(previous,doc,app) in [Release.Decision.SCREEN,Release.Decision.RESOURCES,Release.Decision.BOTH]

# Gói cần tải cho một nhóm: bản ASTC khi updater đã gắn vào danh mục (KiemTheMobile#361), không thì gói trong danh mục.
static func pack(doc:Dictionary,id:String) -> Dictionary:
	var other = doc.packs[id].get("astc4x4")
	return other if preload("region.gd").item(other) else doc.packs[id]

static func required(packs:Dictionary) -> Array:
	return ["world","actors","intro"] if packs.has("intro") else ["world","actors"]

static func integer(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value==int(value)
