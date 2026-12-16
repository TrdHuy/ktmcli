extends RefCounted

const Modify = preload("res://infra/network/driver/bag_modify.gd")
const Sale = preload("res://infra/network/driver/auto_sale.gd")

var mode := str(ProjectSettings.get_setting("ktmcore/goods","script"))
var bridge:RefCounted

func _init():
	if mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmInventory"):
			bridge = ClassDB.instantiate(&"KtmInventory")
		if not bridge:
			push_error("KTM_GOODS missing extension for requests")

func request(op:String,data:Dictionary,role:Dictionary,id:int) -> String:
	if op not in ["sell","bag_modify"]:
		return ""
	var result := ""
	if bridge:
		result = bridge.sale(data,id,role) if op=="sell" else bridge.modify(data,role,id)
		if mode=="native":
			return result
	var original := Sale.request(data,id,role) if op=="sell" else Modify.request(data,role,id)
	if bridge and original!=result:
		push_error("KTM_GOODS mismatch bag request")
	return original
