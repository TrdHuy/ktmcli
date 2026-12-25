extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const GroupName = preload("res://infra/network/driver/group_name.gd")
var pending := {}
var info := {}
var members := {}
var directory := {}
var territories := {}
var opened := false

func clear():
	territories = {}
	opened = false
	directory = {}
	pending = {}
	info = {}
	members = {}

func snapshot() -> Dictionary:
	var view := pending
	pending = {}
	return view

func request(intent:Dictionary,role:Dictionary,tips:Array) -> Array:
	# Each child window in PlayZone re-queries the guild when closed.
	if intent.action in ["leave_list","leave_land","leave_board"]:
		match intent.action:
			"leave_list": members = {}
			"leave_board": directory = {}
			"leave_land":
				opened = false
				territories = {}
		return request({"action":"open"},role,tips)
	if intent.action in ["land","castle","tax"]:
		return land(intent,role)
	match intent.action:
		"recruit": return [50118,str(intent.id)]
		"apply": return [50116,"%d:%d"%[intent.guild,intent.id]]
		"reply":
			if intent.command==50116:
				return [50117,"%d:%d:%d:%d"%[int(intent.accepted),intent.id,intent.group,role[6]]]
			if intent.command==50118:
				return [50119,"%d:%d:%d:%d:%d"%[int(intent.accepted),intent.id,intent.group,role[8],role[1]]]
		"vote","shares","offices","ballot":
			return query(intent,role)
		"donate","withdraw","profit","slogan","quit":
			return treasury(intent,role,tips)
		"members":
			if intent.page>0 and (intent.page==1 or intent.page<=members.get(4,0)):
				return [50102,"%d:%d:%d"%[role[1],role[6],intent.page]]
		"ask","rank","kick":
			return management(intent,role)
		"open":
			if role.get(6,0)>0:
				return [50101,"%d:%d"%[role[1],role[6]]]
			if intent.get("launcher",false):
				tips.append("Bạn chưa có bang hội!")
		"create":
			var title:String = intent.title
			if role[6]>0:
				tips.append("Bản thân đã có bang hội, không thể tạo thêm!")
			elif title.is_empty():
				tips.append("Hãy nhập tên bang hội!")
			elif not GroupName.has_word(title):
				tips.append("Tên không thể chứa ký tự đặc biệt!")
			else:
				pending = {"close":true}
				var ascii := ""
				for c in title:
					ascii += c if c.unicode_at(0)<128 else ("??" if c.unicode_at(0)>65535 else "?")
				return [50100,ascii]
	return []

func receive(code:int,body:PackedByteArray,role:Dictionary,tips:Array) -> Array:
	if code in [50109,50110,50111]:
		return land_result(code,body,role,tips)
	if code in [50105,50106,50107,50115]:
		return board(code,body,role,tips)
	if code in [50108,50113,50114,50120]:
		refresh(code,body)
		return []
	if code in [50102,50103,50104]:
		return membership(code,body,role,tips)
	if code==50100:
		var fields := body.get_string_from_utf8().split(":")
		if fields.size()>=3 and fields[0]=="0" and fields[1].is_valid_int():
			role[6] = fields[1].to_int()
			role[38] = 1
			return request({"action":"open"},role,tips)
	elif code==50101:
		var decoded = Proto.decode("guild_infomation",Proto.unwrap(body),[1])
		if not decoded:
			tips.append("Có lỗi khi truy vấn thông tin bang hội, hãy thử lại!")
		else:
			info = decoded
			pending = {"info":info.duplicate(true)}
	return []

func membership(code:int,body:PackedByteArray,role:Dictionary,tips:Array) -> Array:
	if code==50102:
		var page = Proto.decode("guild_member_data",Proto.unwrap(body))
		if not page:
			tips.append("Có lỗi khi truy vấn danh sách thành viên bang hội, hãy thử lại!")
			return []
		for key in [1,2]:
			if not page[key]:
				page[key] = []
		members = page
		pending = {"members":page.duplicate(true),"rank":role[38],"me":role[1]}
		return []
	var result := body.get_string_from_utf8().get_slice(":",0)
	if not result.is_valid_int():
		return []
	if code==50103 and result.to_int()!=-1:
		role[38] = result.to_int()
	if code==50104 and result.to_int()==1:
		role[6] = 0
		role[38] = 0
	if members:
		members = {}
		pending = {"hide_members":true}
		return request({"action":"members","page":1},role,tips)
	return []

func management(intent:Dictionary,role:Dictionary) -> Array:
	if not members:
		return []
	if intent.action=="kick":
		if role[38]==1 and intent.get("confirmed") and members[1].any(func(row): return row[1]==intent.id):
			return [50104,"%d:%d"%[role[6],intent.id]]
		return []
	if role[1]==intent.id or not members[2].any(func(row): return row[1]==intent.id):
		return []
	if intent.action=="ask":
		return [146,str(intent.id)]
	if role[38] in [1,2] and (intent.rank in [0,3,4] or (intent.rank==2 and role[38]==1)):
		return [50103,"%d:%d"%[intent.id,intent.rank]]
	return []

func treasury(intent:Dictionary,role:Dictionary,tips:Array) -> Array:
	if not info or role[6]<=0 or info[1]!=role[6]:
		return []
	var value:int = intent.get("value",0)
	match intent.action:
		"quit":
			if role[39]==1 and intent.get("confirmed"):
				return [50121,str(role[6])]
		"donate":
			if value>0 and value<=role[7] and intent.get("confirmed"):
				return [50108,"%d:%d:%d"%[role[1],role[6],value]]
		"withdraw":
			if info[10]>1 and value>=1 and value<=info[10]:
				return [50120,str(value)]
			tips.append("Bạn không có tài sản cá nhân trong bang hội!")
		"profit","slogan":
			if role[38] not in [1,2]:
				tips.append("Chỉ có Bang chủ và Phó bang chủ mới có quyền sửa tôn chỉ bang hội!")
			elif intent.action=="slogan":
				if not intent.title.is_empty():
					return [50114,Proto.encode("guild_change_slogan",{1:role[6],2:intent.title})]
				tips.append("Chưa nhập tôn chỉ!")
			elif value>=50 and value<=100:
				return [50113,"%d:%d"%[role[6],value]]
	return []

func refresh(code:int,body:PackedByteArray):
	if not info:
		return
	if code==50114:
		var row = Proto.decode("guild_change_slogan",Proto.unwrap(body))
		if not row:
			return
		info[11] = row[2]
	else:
		var amount := body.get_string_from_ascii().get_slice(":",0)
		if not amount.is_valid_int():
			return
		if code==50108:
			pending = {"donated":amount.to_int()}
			return
		info[8 if code==50113 else 10] = amount.to_int()
	pending = {"info":info.duplicate(true),"update":true}

func query(intent:Dictionary,role:Dictionary) -> Array:
	var page:int = intent.get("page",1)
	if page<=0 or (page>1 and page>directory.get("total",1)):
		return []
	match intent.action:
		"vote": return [50105,"%d:%d:%d"%[role[1],role[6],page]]
		"shares": return [50115,"%d:%d"%[role[6],page]]
		"offices": return [50106,"%d:%d"%[role[1],role[6]]]
		"ballot":
			if directory.get("mode")=="vote" and not directory.data[4] and directory.rows.any(func(row): return row[1]==intent.id):
				return [50107,"%d:%d:%d"%[role[1],role[6],intent.id]]
	return []

func board(code:int,body:PackedByteArray,role:Dictionary,tips:Array) -> Array:
	if code==50107:
		return query({"action":"vote"},role) if directory.get("mode")=="vote" else []
	var config:Array = {50105:["vote","guild_vote_info",5,7,6],50106:["offices","office_rank_info",2,0,0],50115:["shares","guild_share_info",3,2,1]}[code]
	var row = Proto.decode(config[1],Proto.unwrap(body))
	if not row:
		var label:String = {50105:"thành viên ưu tú",50106:"quan hàm",50115:"cổ tức bang hội"}[code]
		tips.append("Có lỗi khi truy vấn danh sách %s, hãy thử lại!"%label)
		return []
	directory = {"mode":config[0],"data":row,"rows":row[config[2]] if row[config[2]] else [],
		"page":row.get(config[3],1),"total":row.get(config[4],1)}
	pending = {"board":directory}
	return []

func invitation(code:int,text:String,role:Dictionary,prompts:Array):
	var fields := text.split(":")
	if fields.size()<4 or not fields[0].is_valid_int() or not fields[2].is_valid_int():
		return
	var question := ""
	if code==50116 and role[6]>0 and role[38]==1:
		question = "[%s], tộc trưởng của gia tộc [%s] xin vào bang hội của bạn, đồng ý không?"
	elif code==50118 and role[6]<=0 and role[39]==1:
		question = "[%s], bang chủ của bang [%s] chiêu mộ gia tộc của bạn, đồng ý không?"
	else:
		return
	var reply := {"op":"guild","action":"reply","id":fields[0].to_int(),"group":fields[2].to_int(),"command":code}
	prompts.append({1:0,2:0,3:"Thông báo",4:question%[fields[1],fields[3]],5:["1"],"guild":reply,
		"highlights":[["[%s]"%fields[1],"24c1ff"],["[%s]"%fields[3],"ffeb04"]]})

func land(intent:Dictionary,role:Dictionary) -> Array:
	if intent.action=="land":
		opened = true
		return [50109,str(role[6])]
	if not opened or role[38] not in [1,2] or not territories.has(intent.id):
		return []
	if intent.action=="castle" and intent.get("confirmed") and territories[intent.id][8]!=1:
		return [50110,"%d:%d"%[role[6],intent.id]]
	if intent.action=="tax" and intent.tax>=1 and intent.tax<=5:
		return [50111,"%d:%d:%d"%[role[6],intent.id,intent.tax]]
	return []

func land_result(code:int,body:PackedByteArray,role:Dictionary,tips:Array) -> Array:
	if not opened:
		return []
	if code!=50109:
		return land({"action":"land"},role)
	var data = Proto.decode("territory_info",Proto.unwrap(body))
	if not data:
		tips.append("Có lỗi khi truy vấn danh sách lãnh thổ, hãy thử lại!")
		return []
	territories = {}
	if data[1]>0 and data[2]:
		for row in data[2]:
			territories[row[2]] = row
	pending = {"land":{"total":maxi(data[1],0),"rows":territories.values(),"edit":role[38] in [1,2]}}
	return []
