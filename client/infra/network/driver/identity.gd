extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var catalog := {}

func apply(command:int,body:PackedByteArray,role:Dictionary,peers:Dictionary,monsters:Dictionary):
	if not role.has(1):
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
