extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const GroupName = preload("res://infra/network/driver/group_name.gd")
var choices := {}
var listing := false
var pending := {}
var roster := {}

func clear():
	listing = false
	roster = {}
	choices.clear()
	pending = {}

func snapshot() -> Dictionary:
	var current := pending
	pending = {}
	return current

func receive(code:int,body:PackedByteArray,tips:Array=[]):
	# A repeated open must not replace the data being edited or confirmed.
	if code==50092:
		if roster:
			return
		var info = Proto.decode("family",Proto.unwrap(body),[1])
		if info==null:
			tips.append("Truy vấn thông tin gia tộc thất bại, hãy thử lại!")
			return
		roster = info
		for field in [2,5,6]:
			if roster[field]==null:
				roster[field] = ""
		for field in [7,9]:
			if not roster[field]:
				roster[field] = []
		pending = {"mode":"roster","data":roster.duplicate(true)}
	elif code in [50084,50087,50089,50090] and roster:
		update(code,body)
	if code==50082:
		pending = {"mode":"close"}
	elif code==50085:
		if listing:
			return
		var rows = Proto.parse(PackedStringArray(["*family_info"]),{1:[]},Proto.unwrap(body))
		if rows==null:
			tips.append("Truy vấn danh sách gia tộc thất bại, hãy thử lại!")
			return
		listing = true
		choices.clear()
		for row in rows[1]:
			for field in [2,3,5,8]:
				if row[field]==null:
					row[field] = ""
			choices[row[1]] = row
		pending = {"mode":"list","rows":rows[1]}

# Packet builders only. The client has no action bound to dissolution.
static func list_packet(role:int) -> Array:
	return [50085,str(role)]

static func destroy_packet(role:int,family:int) -> Array:
	return [50086,"%d:%d"%[role,family]]

func request(intent:Dictionary,role:int,member:int,tips:Array) -> Array:
	match intent.action:
		"open":
			if member<=0:
				tips.append("Bạn chưa có gia tộc!")
			else:
				return [50092,str(member)]
		"close":
			clear()
		"create":
			var title:String = intent.title
			if title.is_empty():
				tips.append("Hãy nhập tên gia tộc!")
			elif not GroupName.has_word(title):
				tips.append("Tên không thể chứa ký tự đặc biệt!")
			else:
				return [50082,"%d:%s"%[role,title]]
		"join":
			if not choices.has(intent.id):
				tips.append("Hãy chọn một gia tộc!")
			elif member>0:
				tips.append("Bạn có gia tộc, không thể gia nhập gia tộc khác!")
			elif choices[intent.id][7]>=30:
				tips.append("Gia tộc này đã đầy, hãy chọn một gia tộc khác!")
			else:
				return [50083,"%d:%d"%[role,intent.id]]
	return []

func update(code:int,body:PackedByteArray):
	if code==50087:
		var text = Proto.decode("change_slogen_family",Proto.unwrap(body))
		if not text:
			return
		roster[5] = text[2]
	else:
		var fields := body.get_string_from_utf8().split(":")
		if fields.size()<2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
			return
		var result := fields[0].to_int()
		var id := fields[1].to_int()
		match code:
			50084:
				if fields.size()!=2 or result<=0:
					return
				roster[7] = roster[7].filter(func(row): return row[1]!=id)
			50089:
				for row in roster[7]:
					if row[1]==result:
						row[4] = id
						break
			50090:
				if result<=0:
					return
				if result==200:
					if fields.size()<8:
						return
					var member := {1:id,2:fields[2]}
					for index in range(3,8):
						if not fields[index].is_valid_int():
							return
						member[index] = fields[index].to_int()
					var existing:int = roster[7].find_custom(func(entry): return entry[1]==id)
					if existing<0:
						roster[7].append(member)
					else:
						roster[7][existing] = member
				roster[9] = roster[9].filter(func(row): return row[2]!=id)
	pending = {"mode":"roster","data":roster.duplicate(true),"update":code}

func manage(intent:Dictionary,actor:Dictionary,tips:Array) -> Array:
	var id:int = actor.get(8,0)
	var rank:int = actor.get(39,0)
	if not roster or roster[1]!=id or not intent.get("confirmed"):
		return []
	if intent.action=="quit":
		if rank!=1 and roster[7]:
			return [50091,"%d:%d"%[actor[1],id]]
		return []
	if rank not in [1,2]:
		return []
	match intent.action:
		"notice","condition":
			if intent.title.is_empty():
				tips.append("Chưa nhập tôn chỉ!")
				return []
			return [50087 if intent.action=="notice" else 50088,Proto.encode("change_slogen_family",{1:id,2:intent.title})]
		"admit","deny":
			for row in roster[9]:
				if row[2]==intent.id:
					return [50090,"%d:%d:%d"%[intent.id,int(intent.action=="admit"),id]]
		"kick","appoint":
			for row in roster[7]:
				if row[1]!=intent.id or row[1]==actor[1] or (rank!=2 and row[4]==1):
					continue
				if intent.action=="kick":
					return [50084,"%d:%d"%[row[1],id]]
				if intent.rank==0 or (rank==1 and intent.rank in [1,2]):
					return [50089,"%d:%d"%[row[1],intent.rank]]
	return []
