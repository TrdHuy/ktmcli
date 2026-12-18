extends "res://infra/network/driver/guild.gd"

const FORMS := {50101:"guild_infomation",50102:"guild_member_data",50105:"guild_vote_info",
	50106:"office_rank_info",50109:"territory_info",50114:"guild_change_slogan",50115:"guild_share_info"}
var core = preload("res://infra/network/driver/core_groups.gd").new(&"KtmGuild","GUILD")

func clear():
	core.clear()
	super.clear()

func snapshot() -> Dictionary:
	return core.publish(super.snapshot())

func request(intent:Dictionary,role:Dictionary,tips:Array) -> Array:
	if intent.action not in ["land","leave_list","leave_board","leave_land"]:
		return super.request(intent,role,tips)
	var packet:Array = core.bridge.window(intent.action,role)
	match intent.action:
		"land": opened = true
		"leave_list": members = {}
		"leave_board": directory = {}
		"leave_land":
			opened = false
			territories = {}
	return packet

func receive(code:int,body:PackedByteArray,role:Dictionary,tips:Array) -> Array:
	var payload
	if FORMS.has(code):
		payload = Proto.decode(FORMS[code],Proto.unwrap(body),[1] if code==50101 else [])
		if not payload:
			# Keep the original localized parse errors and closed-window guards.
			return super.receive(code,body,role,tips)
	elif code in [50107,50110,50111]:
		payload = ""
	elif code in [50108,50113,50120]:
		payload = body.get_string_from_ascii()
	else:
		payload = body.get_string_from_utf8()
	var reply:Array = core.bridge.receive(code,payload,role)
	if not reply:
		return []
	var view:Dictionary = reply[0]
	if view:
		core.received = true
	if reply[2]!=role.get(6,0):
		role[6] = reply[2]
	if reply[3]!=role.get(38,0):
		role[38] = reply[3]
	if view:
		pending = view
		if view.has("info"):
			info = view.info.duplicate(true)
		elif view.has("members"):
			members = view.members.duplicate(true)
		elif view.has("hide_members"):
			members = {}
		elif view.has("board"):
			directory = view.board
		elif view.has("land"):
			territories = {}
			for row in view.land.rows:
				territories[row[2]] = row
	return reply[1]
