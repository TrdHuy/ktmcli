extends "res://infra/network/driver/team.gd"

const FORMS := {50018:"team_info",50020:"team_info",50021:"team_member_changed",
	50024:"team_member_changed",50027:"role_data_mini"}
# Indexed by ktmcore::protocol::TeamTip. Localization stays in Godot.
const TIPS := ["","Tạo nhóm thành công!","Đối phương từ chối lời mời gia nhập tổ đội của bạn!",
	"Yêu cầu xin gia nhập nhóm của bạn bị trưởng nhóm cự tuyệt!",
	"Bạn được bổ nhiệm làm đội trưởng.","%s được bổ nhiệm làm đội trưởng.","Bạn đã rời nhóm.",
	"%s muốn xin vào nhóm.","Bạn đã gia nhập nhóm thành công.","Không thể thêm thành viên khi nhóm đã đầy!",
	"Bạn bị trục xuất khỏi nhóm.","%s bị trục xuất khỏi nhóm.","%s đã rời nhóm.","%s đã gia nhập nhóm."]

var mode := ""
var bridge:RefCounted
var encoder:RefCounted
var compact_id = null
var announced := false
var requested := false
var received := false

func _init():
	mode = str(ProjectSettings.get_setting("ktmcore/team","script"))
	if mode in ["compare","native"]:
		if not ClassDB.class_exists(&"KtmTeam") or not ClassDB.class_exists(&"KtmContacts"):
			push_error("KTM_TEAM missing extension")
			return
		bridge = ClassDB.instantiate(&"KtmTeam")
		encoder = ClassDB.instantiate(&"KtmContacts")

func packet(action:String,other:int,group:int) -> Array:
	if not encoder:
		return request(action,other,group)
	var result:Array = encoder.team_request(action,other,group)
	if mode=="compare":
		var original := request(action,other,group)
		if original!=result:
			push_error("KTM_TEAM mismatch request")
		result = original
	if not requested and result:
		print("KTM_TEAM ",mode," REQUEST")
		requested = true
	return result

func dismiss():
	if bridge:
		bridge.dismiss()
	super.dismiss()

func clear():
	super.clear()
	if bridge:
		bridge.clear()
		bridge.snapshot()
	compact_id = null
	received = false

func take_invite(sender:int,serial:int) -> Dictionary:
	if not bridge:
		return super.take_invite(sender,serial)
	var reply:Dictionary = bridge.take_invite(sender,serial)
	var state:Dictionary = bridge.snapshot(true)
	if mode=="compare":
		var original := super.take_invite(sender,serial)
		if reply!=original or (state and state.invite!=invite):
			push_error("KTM_TEAM mismatch invitation")
		return original
	if state:
		show_invite(state.invite)
		changed = true
	return reply

func ingest(code:int,data:PackedByteArray,me:int,peers:Dictionary={}):
	if not bridge:
		super.ingest(code,data,me,peers)
		return
	# Login assigns id/leader directly. A binding alone is not a received packet.
	bridge.bind_group(id,leader)
	# After 50017 the host seeds a local member from the current character.
	if compact_id==null and members.has(me) and not members[me].has("outfit"):
		compact_id = me
		bridge.local(me,members[me])
	var targets := peers.duplicate(true) if mode=="compare" and code in [50022,50026] else peers
	var row
	if code in [50016,50017,50019,50022,50025,50026]:
		bridge.text(code,data.get_string_from_utf8(),me,targets)
	elif code==50023:
		row = Proto.parse(PackedStringArray(["*team_member_attributes"]),{1:[]},Proto.unwrap(data))
	elif FORMS.has(code):
		row = Proto.decode(FORMS[code],Proto.unwrap(data))
	if row!=null:
		bridge.packet(code,row,me)
	var state:Dictionary = bridge.snapshot(true)
	if state:
		received = true
		if code in [50017,50018,50025] or (code in [50021,50024] and row[1]==compact_id and row[7] in [0,1]):
			compact_id = null
		# Keep the compact local shape until a complete member arrives.
		var live:Dictionary = state.get("live",state.members)
		if compact_id!=null and live.has(compact_id):
			var keys:Array = members[compact_id].keys()
			if code==50023:
				for update in row[1]:
					if update[1]==compact_id:
						keys.append_array(["map","x","y","hp","max_hp","portrait","faction"])
			for key in live[compact_id].keys():
				if key not in keys:
					live[compact_id].erase(key)
		var message:String = TIPS[state.tip]
		state.tip = (message%state.name if "%s" in message else message) if message else tip
	if mode=="compare":
		var pending := changed
		changed = false
		super.ingest(code,data,me,peers)
		if changed==state.is_empty() or targets!=peers or (state and not matches_state(state)):
			push_error("KTM_TEAM mismatch packet "+str(code))
		changed = changed or pending
	elif state:
		apply_state(state)

func matches_state(state:Dictionary) -> bool:
	return state.id==id and state.leader==leader and state.members==roster() \
		and state.requests==applicants and state.invite==invite and state.tip==tip \
		and state.has("live")== (listing!=null) and state.get("live",state.members)==members \
		and (not state.has("show_team") or show_team)

func apply_state(state:Dictionary):
	id = state.id
	leader = state.leader
	members = state.get("live",state.members)
	listing = state.members if state.has("live") else null
	applicants = state.requests
	show_invite(state.invite)
	if state.get("show_team",false):
		panel_open = true
		show_team = true
	tip = state.tip
	changed = true

func show_invite(current:Dictionary):
	# The complete stack lives in the core. Only its top is rendered.
	invitations.clear()
	if current:
		invitations.append(current)
		invitation_serial = maxi(invitation_serial,current.serial)

func snapshot() -> Dictionary:
	var view := super.snapshot()
	if not announced and received and view:
		print("KTM_TEAM ",mode," SNAPSHOT")
		announced = true
	return view
