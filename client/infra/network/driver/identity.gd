extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Updates = preload("res://infra/network/driver/updates.gd")
var catalog := {}

# Peers are redrawn from the current nearby-role entry each frame. The
# notification alone does not overwrite their faction or the local shortcuts.
static func apply_school(body:PackedByteArray,role:Dictionary) -> bool:
	var change = Proto.decode("role_faction_changed",Proto.unwrap(body),[1])
	if not change or change[1]<=0 or change[1]!=role.get(1,-1):
		return false
	role[4] = change[2]
	role[45] = change[3]
	role[30] = "-1|-1|-1|-1|-1|-1|-1|-1|-1|-1"
	role[31] = "-1_0"
	return true

# ktmcore/scene: school, ranks, repute, titles and names are decided by
# ktmcore state/updates, which returns the field writes for the shared rows.
func apply(command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if not role.has(1):
		return
	var core = Core.stateless("scene",&"KtmCharacter")
	if not core:
		return script_apply(command,body,role,peers,monsters)
	if Core.mode("scene")=="native":
		return core_apply(core,command,body,role,peers,monsters)
	var rows := [role.duplicate(true),peers.duplicate(true),monsters.duplicate(true)]
	var decided = core_apply(core,command,body,rows[0],rows[1],rows[2])
	var original = script_apply(command,body,role,peers,monsters)
	Core.check("scene","identity %d"%command,[decided,rows],[original,[role,peers,monsters]])
	return original

func core_apply(core:RefCounted,command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if command==50003:
		var change = Proto.decode("role_faction_changed",Proto.unwrap(body),[1])
		if not change:
			return false
		var result:Dictionary = core.apply(command,change,role,peers,monsters)
		Updates.write(result.writes,role,peers,{},monsters)
		return result.applied
	if command in [213,50070,50122,50133,50130,50131]:
		var titles := PackedInt64Array(catalog.keys().map(func(key): return int(key)))
		Updates.write(core.text(command,body.get_string_from_utf8(),role,peers,titles).writes,role,peers)
		return
	var row
	if command==50069:
		row = Proto.decode("repute_info",body)
	elif command in [50067,50068]:
		row = Proto.decode("g2_c_role_name_changed" if command==50068 else "g2_c_role_title_changed",body,[1])
	if row:
		Updates.write(core.apply(command,row,role,peers,monsters).writes,role,peers,{},monsters)

func script_apply(command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if not role.has(1):
		return
	if command==50003:
		return apply_school(body,role)
	if command in [50070,50122,50133]:
		update_ranks(command,body.get_string_from_utf8(),role,peers)
		return
	# PlayZone_Network.cs CMD_SPR_GMAUTH: two fields, only the flag is read.
	if command==213:
		var fields := body.get_string_from_utf8().split(":")
		var auth = rank_number(fields[1].strip_edges(),false) if fields.size()==2 else null
		if auth!=null:
			role[43] = auth
		return
	if command==50069:
		var info = Proto.decode("repute_info",body)
		if info and role.get(59) is Array:
			for entry in role[59]:
				if entry[1]==info[1]:
					entry[2] = info[2]
					entry[3] = info[3]
					break
		return
	if command in [50130,50131]:
		var fields := body.get_string_from_utf8().split(":")
		if fields.size()<2 or not fields[0].is_valid_int() or not fields[1].is_valid_int():
			return
		var id := fields[0].to_int()
		var title := fields[1].to_int()
		if command==50130:
			var actor:Dictionary = role if id==role[1] else peers.get(id,{})
			if actor:
				actor[64] = title
		elif catalog.has(str(title)):
			if id==1:
				if not role.get(63) is Array:
					role[63] = []
				if not role[63].has(title):
					role[63].append(title)
			elif id==-1 and role.get(63) is Array:
				role[63] = role[63].filter(func(item):return item!=title)
		return
	var row = Proto.decode("g2_c_role_name_changed" if command==50068 else "g2_c_role_title_changed",body,[1])
	if not row:
		return
	var player:Dictionary = role if role[1]==row[1] else peers.get(row[1],{})
	if player:
		if command==50068:
			player[2] = row[2]
		else:
			player[57] = row[2]
			player[58] = row[3]
	elif monsters.has(row[1]):
		monsters[row[1]][2 if command==50068 else 3] = row[2]

# Match Int32.Parse / Int64.Parse, including leading zeros. Godot to_int
# otherwise accepts out-of-range decimals and can replace a valid score.
static func rank_number(token:String,wide:bool):
	if not token.is_valid_int():
		return null
	var negative := token.begins_with("-")
	var digits := token.lstrip("+-").lstrip("0")
	if digits.is_empty():
		return 0
	var limit := "2147483648" if negative else "2147483647"
	if wide:
		limit = "9223372036854775808" if negative else "9223372036854775807"
	if digits.length()>limit.length() or (digits.length()==limit.length() and digits>limit):
		return null
	if wide and negative and digits==limit:
		return -9223372036854775807-1
	return -digits.to_int() if negative else digits.to_int()

func update_ranks(command:int,text:String,role:Dictionary,peers:Dictionary):
	var fields := text.split(":")
	var count:int = {50070:2,50122:6,50133:4}[command]
	if fields.size()<count:
		return
	var values := []
	for i in count:
		var token := fields[i].strip_edges()
		var number = rank_number(token,command==50070 and i==1)
		if number==null:
			return
		values.append(number)
	if command==50133:
		role[47] = values[0]
		role[46] = values[1]
		return
	var actor:Dictionary = role if values[0]==role[1] else peers.get(values[0],{})
	if not actor:
		return
	if command==50070:
		actor[60] = values[1]
	else:
		for i in 5:
			actor[[6,38,8,39,62][i]] = values[i+1]
