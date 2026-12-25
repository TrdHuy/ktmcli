extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
const ORDER_TYPES := ["equip_enhance","crystal_stone_compose","crystal_stone_split","signet_enhance",
	"change_equip_data","g2_c_equip_refine","g2_c_input_equip_and_materials","g2_c_input_items","g2_c_open_ui",
	"c2_g_input_equip_and_materials","c2_g_input_items"]
const NOTICES := ["","Trang bị thành công!","Gỡ trang bị thành công!"]

var bridge:RefCounted
var codec:RefCounted
var announced := {}

func _init():
	codec = KtmProtobufCodec.new()
	var types := {"items":"*goods_data","goods_data":Layouts.TYPES.goods_data,"add_goods_data":Layouts.TYPES.add_goods_data}
	var defaults := {"items":{1:[]},"goods_data":Proto.initial("goods_data"),"add_goods_data":Proto.initial("add_goods_data")}
	for key in ORDER_TYPES:
		types[key] = Layouts.TYPES[key]
		defaults[key] = Proto.initial(key)
	if codec.configure(types,defaults):
		bridge = KtmInventory.new()

func mark(code:int):
	if not announced.has(code):
		print("KTM_GOODS native ",code)
		announced[code] = true

func decode(code:int,body:PackedByteArray):
	var packet := Proto.unwrap(body) if code==130 else body
	var decoded
	decoded = codec.decode_message("add_goods_data",packet,[1,3]) if code==130 else codec.decode_message("items",packet,[])
	if code==237 and decoded!=null:
		mark(237)
	return decoded

# Clone only the two relevant role fields for a side-effect-free comparison.
func target(role:Dictionary) -> Dictionary:
	return role

func add(role:Dictionary,data:Dictionary) -> Dictionary:
	var shadow := target(role)
	var event:Dictionary = bridge.add_item(shadow,data)
	if event:
		mark(130)
	return event

func change(role:Dictionary,body:PackedByteArray) -> Dictionary:
	var shadow := target(role)
	var event:Dictionary = bridge.change_item(shadow,body)
	if event.has("notice"):
		event.notice = NOTICES[event.notice]
		mark(131)
	return event

func notice(code:int,role:Dictionary,body:PackedByteArray) -> bool:
	var changed := false
	var shadow:Dictionary
	shadow = target(role)
	if code==163:
		changed = bridge.forge_notice(shadow,body.get_string_from_utf8())
	else:
		var update = codec.decode_message("goods_data",Proto.unwrap(body),[1])
		if update!=null:
			changed = bridge.properties(shadow,update)
	if changed:
		mark(code)
	return changed

func order(data:Dictionary) -> PackedByteArray:
	var code:int = data.command
	var submitting := code in [50078,50079]
	var packet := PackedByteArray()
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
	return packet

func forge_result(code:int,body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	result = bridge.forge_result(code,body.get_string_from_utf8())
	return result

func form(code:int,body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	var schema := "g2_c_input_equip_and_materials" if code==50079 else "g2_c_input_items"
	var row = codec.decode_message(schema,body,[])
	if row!=null:
		result = bridge.open_submission(code,row)
	return result

func window(body:PackedByteArray) -> Dictionary:
	var result:Dictionary = {}
	var row = codec.decode_message("g2_c_open_ui",body,[1])
	if row!=null and bridge.window(row,false):
		result = row
	return result

func closable(key:String) -> bool:
	return bridge.window({1:key},true)

func equipment(body:PackedByteArray,leader:int,peers:Dictionary,live:Dictionary,steering:Array,bag:Array):
	const Equip = preload("res://infra/network/driver/equip_change.gd")
	var packet = codec.decode_message("change_equip_data",Proto.unwrap(body),[1])
	if packet!=null:
		bridge.equipment(packet,leader,peers,live,steering,bag)
