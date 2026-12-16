extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const COMMANDS := [50047,50048,50049,50075,50137,50138]

static func encode(cmd:int,order:Dictionary) -> PackedByteArray:
	match cmd:
		50047:
			return Proto.encode("equip_enhance",{1:order.item,2:order.stones,3:order.currency})
		50048:
			return Proto.encode("crystal_stone_compose",{1:order.stones,2:order.currency})
		50049:
			return Proto.encode("crystal_stone_split",{1:order.item,2:order.currency})
		50075:
			return Proto.encode("signet_enhance",{1:order.item,2:order.stones,3:order.kind})
		50137:
			return Proto.encode("g2_c_equip_refine",{1:order.item,2:order.recipe,3:order.stones,4:order.product})
		50138:
			return str(order.item).to_ascii_buffer()
	return PackedByteArray()

static func result(cmd:int,body:PackedByteArray) -> Dictionary:
	if cmd not in COMMANDS:
		return {}
	if cmd==50137:
		return {"command":cmd,"close":true}
	if cmd==50138:
		return {"command":cmd,"clear":true}
	var value := body.get_string_from_utf8().get_slice(":",0).strip_edges()
	if not value.is_valid_int():
		return {}
	var code := value.to_int()
	if code < -2147483648 or code > 2147483647:
		return {}
	if code==1 or (cmd==50047 and code!=-1):
		return {"command":cmd,"clear":true,"effect":code==1 and cmd in [50047,50075],
			"refresh":code==1 and cmd in [50047,50049,50075],"remove_source":cmd==50049}
	return {}
