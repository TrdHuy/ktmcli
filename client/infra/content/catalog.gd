extends RefCounted

static func valid(doc, version:int) -> bool:
	if not doc is Dictionary or doc.get("schema")!=1 or not doc.get("packs") is Dictionary:
		return false
	if not doc.get("version") is String or doc.version.is_empty():
		return false
	if not integer(doc.get("min_app")) or not integer(doc.get("max_app")):
		return false
	if version<int(doc.min_app) or version>int(doc.max_app):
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
		if not digest is String or digest.length()!=64 or not digest.is_valid_hex_number(false):
			return false
		if item.get("url")!=id+".zip" or not integer(item.get("size")):
			return false
		if int(item.size)<=0 or int(item.size)>67108864:
			return false
	return true

static func required(packs:Dictionary) -> Array:
	return ["world","actors","intro"] if packs.has("intro") else ["world","actors"]

static func integer(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and value==int(value)
