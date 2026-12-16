extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const LIMIT := 6
var id := -1
var leader := -1
var members := {}
var applicants := {}
# Each incoming invitation owns a different pair of reply targets.
var invitations:Array[Dictionary] = []
var invitation_serial := 0
var invite:Dictionary:
	get: return invitations.back() if invitations else {}
var changed := false
var tip := ""
var show_team := false

# The management window receives a one-off list. The mini panel and map
# continue to follow the live group while that window is open.
var panel_open := false
var listing = null

func roster() -> Dictionary:
	return listing if listing!=null else members

func dismiss():
	panel_open = false
	listing = null
	show_team = false

func clear():
	dismiss()
	reset_group()

func reset_group():
	listing = null
	id = -1
	leader = -1
	members = {}
	applicants = {}
	invitations.clear()
	tip = ""
	changed = true

func take_invite(sender:int,serial:int) -> Dictionary:
	for index in range(invitations.size()-1,-1,-1):
		var row := invitations[index]
		if serial!=0 and row.serial!=serial:
			continue
		if row.from!=sender:
			return {}
		invitations.remove_at(index)
		changed = true
		return row
	return {}

static func request(op:String,other:int,team:int) -> Array:
	match op:
		"create": return [50017,""]
		"info": return [50020,""]
		"invite": return [50016,str(other)]
		"request": return [50027,str(other)]
		"accept": return [50018,"-1|%d"%team]
		"approve": return [50018,"%d|%d"%[other,team]]
		"decline": return [50019,"%d|-1|0"%other]
		"reject": return [50019,"-1|%d|1"%other]
		"kick": return [50021,str(other)]
		"promote": return [50022,str(other)]
		"leave": return [50025,""]
	return []

func snapshot() -> Dictionary:
	if not changed:
		return {}
	changed = false
	var result := {"id":id,"leader":leader,"members":roster().duplicate(true),
		"requests":applicants.duplicate(true),"invite":invite.duplicate(),"tip":tip}
	if listing!=null:
		result.live = members.duplicate(true)
	if show_team:
		result.show_team = true
		show_team = false
	tip = ""
	return result

static func person(row:Dictionary) -> Dictionary:
	return {"name":row[3],"level":row[7],"map":row[24],"x":row[8],"y":row[9],"hp":row[11],
		"max_hp":row[12],"portrait":row[25],"faction":row[5],"sex":row[4],
		"outfit":{1:row[15],3:row[16],0:row[18],15:row[19]},"forge":row[17],"series":row[26]}

func ingest(code:int,data:PackedByteArray,me:int,peers:Dictionary={}):
	if code in [50016,50017,50019,50022,50025,50026]:
		var fields := data.get_string_from_utf8().split(":")
		if code!=50025 and not fields[0].is_valid_int():
			return
		var first := fields[0].to_int()
		match code:
			50016:
				if fields.size()!=3 or not fields[1].is_valid_int():
					return
				invitation_serial += 1
				invitations.append({"team":first,"from":fields[1].to_int(),"name":fields[2],"serial":invitation_serial})
			50017:
				reset_group()
				id = first
				leader = me
				tip = "Tạo nhóm thành công!"
			50019:
				if fields.size()!=3 or not fields[1].is_valid_int() or not fields[2].is_valid_int():
					return
				applicants.erase(fields[1].to_int())
				if me==first and fields[2]=="0":
					tip = "Đối phương từ chối lời mời gia nhập tổ đội của bạn!"
				elif me==fields[1].to_int() and fields[2]=="1":
					tip = "Yêu cầu xin gia nhập nhóm của bạn bị trưởng nhóm cự tuyệt!"
			50022:
				if fields.size()<2:
					return
				leader = first
				for member in members:
					if peers.has(member):
						peers[member][35] = leader
				applicants.clear()
				tip = "Bạn được bổ nhiệm làm đội trưởng." if first==me else "%s được bổ nhiệm làm đội trưởng."%fields[1]
			50025:
				var waiting := applicants
				reset_group()
				applicants = waiting
				applicants.erase(me)
				tip = "Bạn đã rời nhóm."
			50026:
				# This packet targets a nearby sprite, never our own roster.
				if first!=me and peers.has(first) and fields.size()==3 and fields[1].is_valid_int() and fields[2].is_valid_int():
					peers[first][34] = fields[1].to_int()
					peers[first][35] = fields[2].to_int()
				return
	elif code==50023:
		var rows = Proto.parse(PackedStringArray(["*team_member_attributes"]),{1:[]},Proto.unwrap(data))
		if rows==null:
			return
		for row in rows[1]:
			for target in [members,listing]:
				if target==null or not target.has(row[1]):
					continue
				var entry:Dictionary = target[row[1]]
				for i in 7:
					entry[["map","x","y","hp","max_hp","portrait","faction"][i]] = row[i+2]
	else:
		var forms := {50018:"team_info",50020:"team_info",50021:"team_member_changed",
			50024:"team_member_changed",50027:"role_data_mini"}
		if not forms.has(code):
			return
		var row = Proto.decode(forms[code],Proto.unwrap(data))
		if row==null:
			return
		match code:
			50027:
				applicants[row[2]] = person(row)
				tip = "%s muốn xin vào nhóm."%row[3]
			50018,50020:
				if code==50018:
					listing = null
					tip = "Bạn đã gia nhập nhóm thành công."
					id = row[1]
					leader = row[2]
					invitations.clear()
					applicants.erase(me)
				else:
					if panel_open:
						return
					panel_open = true
					listing = {}
					show_team = true
				var target := roster()
				target.clear()
				for entry in row[3] if row[3] else []:
					if target.size()>=LIMIT:
						tip = "Không thể thêm thành viên khi nhóm đã đầy!"
					target[entry[2]] = person(entry)
			50021,50024:
				if code==50021 and row[7]!=0:
					return
				if row[7]==0:
					if row[1]==me:
						reset_group()
						tip = "Bạn bị trục xuất khỏi nhóm." if code==50021 else "Bạn đã rời nhóm."
					else:
						members.erase(row[1])
						if listing!=null:
							listing.erase(row[1])
						tip = ("%s bị trục xuất khỏi nhóm." if code==50021 else "%s đã rời nhóm.")%row[8]
				elif row[7]==1:
					members[row[1]] = {"map":row[2],"x":row[3],"y":row[4],"hp":row[5],"max_hp":row[6],
						"name":row[8],"faction":row[9],"level":row[10],"portrait":row[17],
						"sex":0,"outfit":{1:row[12],3:row[13],0:row[15],15:row[16]},"forge":row[14],"series":0}
					if listing!=null:
						listing[row[1]] = members[row[1]].duplicate(true)
					applicants.erase(row[1])
					tip = "%s đã gia nhập nhóm."%row[8]
					if roster().size()>LIMIT:
						tip = "Không thể thêm thành viên khi nhóm đã đầy!"
	changed = true
