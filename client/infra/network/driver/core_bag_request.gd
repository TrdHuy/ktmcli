extends RefCounted

var bridge:RefCounted

func _init():
	bridge = KtmInventory.new()

func request(op:String,data:Dictionary,role:Dictionary,id:int) -> String:
	if op not in ["sell","bag_modify"]:
		return ""
	var result := ""
	result = bridge.sale(data,id,role) if op=="sell" else bridge.modify(data,role,id)
	return result
