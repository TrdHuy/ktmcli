extends RefCounted
const Digest = preload("res://infra/content/resource_digest.gd")
const Buffers = preload("res://infra/content/browser_buffers.gd")

static func item(row) -> bool:
	if not row is Dictionary or not row.get("sha256") is String:
		return false
	var digest:String = row.sha256
	if not Digest.valid(digest) or digest.to_lower()!=digest:
		return false
	if row.get("url")!="regions/"+digest+".zip" or typeof(row.get("size")) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	return row.size==int(row.size) and row.size>0 and row.size<=67108864

static func valid(doc,id:int) -> bool:
	if not doc is Dictionary or doc.get("map")!=id or typeof(doc.get("side")) not in [TYPE_INT,TYPE_FLOAT]:
		return false
	if doc.side!=int(doc.side) or int(doc.side) not in [128,256,512,1024]:
		return false
	if not doc.get("bounds") is Array or doc.bounds.size()!=4:
		return false
	for n in doc.bounds:
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or n!=int(n) or n<1 or n>doc.side*20:
			return false
	if doc.bounds[2]>=doc.side or doc.bounds[3]>=doc.side:
		return false
	return item(doc.get("images")) and item(doc.get("grid"))

static func unpack(doc:Dictionary,path:String) -> Dictionary:
	var zip := ZIPReader.new()
	if Buffers.open(zip,path)!=OK:
		return {}
	var mask := Buffers.read(zip,"land.bin",0,true)
	var zones := Buffers.read(zip,"zones.bin",mask.size(),true)
	var marks = JSON.parse_string(Buffers.read(zip,"points.json",mask.size()+zones.size(),true).get_string_from_utf8())
	zip.close()
	if mask.size()!=doc.side*doc.side or zones.size()!=mask.size() or not marks is Dictionary:
		return {}
	for kind in ["npc","monster","gather","portal"]:
		if not marks.get(kind) is Array:
			return {}
		for marker in marks[kind]:
			if not marker is Array or marker.size()!=(9 if kind=="portal" else 4):
				return {}
			for i in marker.size():
				if i==1:
					if not marker[i] is String:
						return {}
				elif typeof(marker[i]) not in [TYPE_INT,TYPE_FLOAT] or marker[i]!=int(marker[i]):
					return {}
	return {"id":int(doc.map),"side":int(doc.side),"bounds":doc.bounds,
		"mask":mask,"zones":zones,"markers":marks}
