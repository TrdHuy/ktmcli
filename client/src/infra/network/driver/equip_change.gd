extends RefCounted

const Codec = preload("res://infra/network/driver/proto.gd")
const Queue = preload("res://infra/network/driver/role_queue.gd")
# Order used by the short player record and wardrobe.
const SLOTS := [1,3,0,15,10]

static func receive(body:PackedByteArray,leader:int,peers:Dictionary,live:Dictionary,steering:Array,bag:Array):
	var packet = Codec.decode("change_equip_data",Codec.unwrap(body),[1])
	if packet==null or packet[1]<=0:
		return
	var id:int = packet[1]
	var slot:int = packet[3]
	var art := {}
	if slot==-1:
		var goods = packet[2]
		if goods==null or goods[2]<=0:
			return
		slot = goods[3]
		art = {2:goods[2],4:goods[4],13:goods[13]}
	if slot<0:
		return
	if id==leader:
		# A visual broadcast need not include an inventory DB id. Only the
		# owner's inventory deltas and full snapshots may change ownership.
		bag.append({"amount":0,"body_slot":slot,"appearance":art})
		return
	var row:Dictionary = peers.get(id,{})
	var index := SLOTS.find(slot)
	if index<0 or not row.has("appearance") or row.appearance.size()!=SLOTS.size():
		return
	# Previously queued equipment snapshots must not change retroactively.
	row.appearance = row.appearance.duplicate()
	row.appearance[index] = art.get(2,-1)
	if slot==3:
		row.forge = art.get(4,0)
		row.series = art.get(13,0)
	if live.has(id):
		steering.append(Queue.equipment(row))
