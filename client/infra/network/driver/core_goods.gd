extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
const Bag = preload("res://infra/network/driver/belongings.gd")
const Forge = preload("res://infra/network/driver/forge_notice.gd")
const Properties = preload("res://infra/network/driver/goods_notice.gd")
const NOTICES := ["","Trang bị thành công!","Gỡ trang bị thành công!"]

var mode := str(ProjectSettings.get_setting("ktmcore/goods","script"))
var bridge:RefCounted
var codec:RefCounted
var announced := {}

func _init():
	if mode not in ["native","compare"]:
		return
	if ClassDB.class_exists(&"KtmInventory") and ClassDB.class_exists(&"KtmProtobufCodec"):
		codec = ClassDB.instantiate(&"KtmProtobufCodec")
		var types := {"items":"*goods_data","goods_data":Layouts.TYPES.goods_data,"add_goods_data":Layouts.TYPES.add_goods_data}
		var defaults := {"items":{1:[]},"goods_data":Proto.initial("goods_data"),"add_goods_data":Proto.initial("add_goods_data")}
		if codec.configure(types,defaults):
			bridge = ClassDB.instantiate(&"KtmInventory")
	if not bridge:
		push_error("KTM_GOODS missing extension")

func mark(code:int):
	if not announced.has(code):
		print("KTM_GOODS ",mode," ",code)
		announced[code] = true

func decode(code:int,body:PackedByteArray):
	var packet := Proto.unwrap(body) if code==130 else body
	var decoded
	if bridge:
		decoded = codec.decode_message("add_goods_data",packet,[1,3]) if code==130 else codec.decode_message("items",packet,[])
		if code==237 and decoded!=null:
			mark(237)
		if mode=="native":
			return decoded
	var original = Proto.decode("add_goods_data",packet,[1,3]) if code==130 else Proto.parse(PackedStringArray(["*goods_data"]),{1:[]},packet)
	if bridge and decoded!=original:
		push_error("KTM_GOODS mismatch decode "+str(code))
	return original

# Clone only the two relevant role fields for a side-effect-free comparison.
func target(role:Dictionary) -> Dictionary:
	if mode=="native":
		return role
	var shadow := {27:role.get(27)}
	if role.has(1):
		shadow[1] = role[1]
	return shadow.duplicate(true)

func add(role:Dictionary,data:Dictionary) -> Dictionary:
	if not bridge:
		return Bag.add(role,data)
	var shadow := target(role)
	var event:Dictionary = bridge.add_item(shadow,data)
	if event:
		mark(130)
	if mode=="compare":
		var original := Bag.add(role,data)
		if original!=event or role.get(27)!=shadow.get(27):
			push_error("KTM_GOODS mismatch add")
		return original
	return event

func change(role:Dictionary,body:PackedByteArray) -> Dictionary:
	if not bridge:
		return Bag.change(role,body)
	var shadow := target(role)
	var event:Dictionary = bridge.change_item(shadow,body)
	if event:
		event.notice = NOTICES[event.notice]
		mark(131)
	if mode=="compare":
		var original := Bag.change(role,body)
		if original!=event or role.get(27)!=shadow.get(27):
			push_error("KTM_GOODS mismatch delta")
		return original
	return event

func notice(code:int,role:Dictionary,body:PackedByteArray) -> bool:
	var changed := false
	var shadow:Dictionary
	if bridge:
		shadow = target(role)
		if code==163:
			changed = bridge.forge_notice(shadow,body.get_string_from_utf8())
		else:
			var update = codec.decode_message("goods_data",Proto.unwrap(body),[1])
			if update!=null:
				changed = bridge.properties(shadow,update)
		if changed:
			mark(code)
		if mode=="native":
			return changed
	var original := Forge.apply(role,body) if code==163 else Properties.apply(role,body)
	if bridge and (changed!=original or role.get(27)!=shadow.get(27)):
		push_error("KTM_GOODS mismatch notice "+str(code))
	return original
