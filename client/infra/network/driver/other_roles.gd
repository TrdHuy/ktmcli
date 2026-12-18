extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const QUERIES := {"location":50066,"info":50099,"equipment":111}

static func request(intent:Dictionary,role:int) -> Array:
	match intent.action:
		"rank":
			return [50076,"%d:%d:%d"%[role,intent.type,intent.page]]
		"find":
			# The search endpoint decodes ASCII. Match the replacement of each UTF-16 unit.
			var text := ""
			for ch in intent.name:
				text += ch if ch.unicode_at(0)<128 else ("??" if ch.unicode_at(0)>65535 else "?")
			return [50065,text]
		_:
			if QUERIES.has(intent.action):
				return [QUERIES[intent.action],str(intent.role)]
	return []

static func receive(code:int,body:PackedByteArray,people:Array,tips:Array):
	var data := Proto.unwrap(body)
	var row
	match code:
		50065:
			# An empty list still opens the search window and clears old results.
			row = Proto.parse(PackedStringArray(["*role_data_mini"]),{1:[]},data)
		50066,50099:
			row = Proto.decode("role_data_mini",data,[2])
		50076:
			row = Proto.decode("ranking",data)
		111:
			row = Proto.decode("role_data",data,[1])
			if not row or row[1]<=0:
				tips.append("Kiểm tra thông tin người chơi thất bại, hãy thử lại sau giây lát!")
				return
	if row!=null:
		people.append([code,row])
