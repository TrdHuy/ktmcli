extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
const Bag = preload("res://infra/network/driver/belongings.gd")
const Forge = preload("res://infra/network/driver/forge_notice.gd")
const Properties = preload("res://infra/network/driver/goods_notice.gd")
const Orders = preload("res://infra/network/driver/forge.gd")
const Submission = preload("res://infra/network/driver/submission.gd")
const ORDER_TYPES := ["equip_enhance","crystal_stone_compose","crystal_stone_split","signet_enhance",
	"change_equip_data","g2_c_equip_refine","g2_c_input_equip_and_materials","g2_c_input_items","g2_c_open_ui",
	"c2_g_input_equip_and_materials","c2_g_input_items"]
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
		for key in ORDER_TYPES:
			types[key] = Layouts.TYPES[key]
			defaults[key] = Proto.initial(key)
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
	if event.has("notice"):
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

func order(data:Dictionary) -> PackedByteArray:
	var code:int = data.command
	var submitting := code in [50078,50079]
	var packet := PackedByteArray()
	if bridge:
		if submitting:
			var schema := "c2_g_input_equip_and_materials" if code==50079 else "c2_g_input_items"
			var fields:Dictionary = bridge.submission(data)
			if fields:
				packet = codec.encode_message(schema,fields)
		else:
			var fields:Array = bridge.forge_fields(code,data)
			if fields.size()==2:
				packet = codec.encode_message(fields[0],fields[1])
			elif fields.size()==1:
				packet = fields[0].to_ascii_buffer()
		if mode=="native":
			return packet
	var original := Submission.encode(data) if submitting else Orders.encode(code,data)
	if bridge and original!=packet:
		push_error("KTM_GOODS mismatch order")
	return original

func forge_result(code:int,body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	if bridge:
		result = bridge.forge_result(code,body.get_string_from_utf8())
		if mode=="native":
			return result
	var original := Orders.result(code,body)
	if bridge and result!=original:
		push_error("KTM_GOODS mismatch forge result")
	return original

func form(code:int,body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	if bridge:
		var schema := "g2_c_input_equip_and_materials" if code==50079 else "g2_c_input_items"
		var row = codec.decode_message(schema,body,[])
		if row!=null:
			result = bridge.open_submission(code,row)
		if mode=="native":
			return result
	var original := Submission.open(code,body)
	if bridge and result!=original:
		push_error("KTM_GOODS mismatch form")
	return original

func window(body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	if bridge:
		var row = codec.decode_message("g2_c_open_ui",body,[1])
		if row!=null and bridge.window(row,false):
			result = row
		if mode=="native":
			return result
	var original := Submission.window(body)
	if bridge and result!=original:
		push_error("KTM_GOODS mismatch window")
	return original

func closable(key:String) -> bool:
	var result:bool = bridge and bridge.window({1:key},true)
	if bridge and mode=="native":
		return result
	var original := key in Submission.CLOSABLE
	if bridge and result!=original:
		push_error("KTM_GOODS mismatch closable")
	return original

func equipment(body:PackedByteArray,leader:int,peers:Dictionary,live:Dictionary,steering:Array,bag:Array):
	const Equip = preload("res://infra/network/driver/equip_change.gd")
	if not bridge:
		Equip.receive(body,leader,peers,live,steering,bag)
		return
	var packet = codec.decode_message("change_equip_data",Proto.unwrap(body),[1])
	if mode=="native":
		if packet!=null:
			bridge.equipment(packet,leader,peers,live,steering,bag)
		return
	var shadow := peers.duplicate(true)
	var actions := []
	var changes := []
	var start := steering.size()
	var first := bag.size()
	if packet!=null:
		bridge.equipment(packet,leader,shadow,live,actions,changes)
	Equip.receive(body,leader,peers,live,steering,bag)
	if shadow!=peers or actions!=steering.slice(start) or changes!=bag.slice(first):
		push_error("KTM_GOODS mismatch equipment")
