extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")

static func decode(command:int,packet:PackedByteArray) -> Array:
	var data := Proto.unwrap(packet)
	if command==45014:
		var result = Proto.decode("skill_result",data,[2,3])
		return [result] if result!=null else []
	if command==45022:
		var batch = Proto.parse(PackedStringArray(["*skill_result"]),{1:[]},data)
		if batch!=null:
			return batch[1]
	return []

static func apply(row:Dictionary,player:Dictionary,monsters:Dictionary,peers:Dictionary,bots:Dictionary={}) -> Dictionary:
	if player.is_empty() or row[3]==0:
		return {}
	var target:int = row[2]
	var leader:bool = player[1]==target
	var outgoing:bool = row[1]==player[1]
	var monster := monsters.has(target)
	if leader:
		if not outgoing:
			player[16] = row[5]
	elif monster:
		monsters[target][9] = row[5]
	elif peers.has(target):
		peers[target][16] = row[5]
	elif not outgoing or not bots.has(target):
		return {}
	return {"target":target,"show":leader or outgoing,"monster":monster,"leader":leader,
		"taken":not outgoing,"kind":row[3],"amount":row[4],"hp":row[5]}
