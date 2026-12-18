extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Wire = preload("res://infra/network/driver/wire.gd")
var bridge := KtmStorage.new()
# Warehouse rows reuse the bag notifications decided by ktmcore protocol/storage.
var items := KtmInventory.new()
const NOTICES := ["","Trang bị thành công!","Gỡ trang bị thành công!"]
const ANSWERS := {
	-1:"Số bạc trong túi không đủ!",
	-2:"Số bạc trong thương khố không đủ!",
	-3:"Số bạc mang theo đã vượt quá giới hạn!",
	0:"Rút bạc thành công!",
	1:"Gửi bạc thành công!"
}
var rows := []
var opening := false
var changed := false

func clear():
	rows = []
	opening = false
	changed = false

func snapshot(character:Dictionary) -> Dictionary:
	var state := {"open":opening,"changed":changed,"rows":rows,"silver":character.get(42,0)}
	opening = false
	changed = false
	return state

func receive(command:int,body:PackedByteArray,character:Dictionary,tips:Array):
	if command in [206,244]:
		var result = Proto.parse(PackedStringArray(["*goods_data"]),{1:[]},Proto.unwrap(body))
		if result!=null:
			rows = result[1]
			changed = true
			opening = opening or command==206
		return
	var parsed = number(body.get_string_from_utf8())
	if parsed==null:
		return
	var value:int = parsed
	if command==764:
		character[42] = value
	elif command==762:
		tips.append(ANSWERS.get(value,"Thao tác thất bại, mã lỗi: %d!"%value))

# The second field of a "role:value" reply, or null.
func number(text:String):
	return bridge.value(text)

func add(character:Dictionary,data:Dictionary) -> Dictionary:
	if data[7]!=1 or character.get(1)!=data[1]:
		return {}
	# Reuse the ordinary notification decoder with an isolated destination list.
	var local := data.duplicate()
	local[7] = 0
	var event := belongings_add({1:data[1],27:rows},local)
	if event:
		event.row[7] = 1
		changed = true
	return event

func belongings_add(role:Dictionary,data:Dictionary) -> Dictionary:
	return items.add_item(role,data)

func belongings_change(role:Dictionary,body:PackedByteArray) -> Dictionary:
	var shadow := role
	var event:Dictionary = items.change_item(shadow,body)
	if event:
		event.notice = NOTICES[event.notice]
	return event

# 174 comes before the add (130) at the new site. Unity looks in the bag first.

func moved(character:Dictionary,body:PackedByteArray) -> Dictionary:
	var text := body.get_string_from_utf8()
	var event := {}
	event = items.remove_item(character,rows,text)
	if event and not event.bag:
		changed = true
	return event

func change(character:Dictionary,body:PackedByteArray) -> Dictionary:
	var event := belongings_change({27:rows},body)
	if event.is_empty():
		return {}
	changed = true
	var row:Dictionary = event.row
	if row[9]>0 and row[7]==0:
		rows.erase(row)
		if character.get(27)==null:
			character[27] = []
		character[27].append(row)
	return {"row":row,"item":row[2],"amount":0}

func request(data:Dictionary,role:Dictionary,role_id:int,role_name:String,tips:Array) -> Array:
	var now := Time.get_ticks_msec()
	var notes := []
	var actual := core_request(data,role,role_id,role_name,notes,now)
	tips.append_array(notes)
	return actual

func advert(data:Dictionary,role_name:String,row:Dictionary,now:int) -> Array:
	var body := Proto.encode("sprite_chat",{1:role_name,2:data.to,3:data.content,4:data.channel,5:[row]})
	return [159,Wire.payload(159,body,now)]

# The host picks rows, ktmcore decides eligibility and writes the lines.
func core_request(data:Dictionary,role:Dictionary,role_id:int,role_name:String,tips:Array,now:int) -> Array:
	match data.action:
		"sort":
			if role.get(27):
				return [244,str(role_id)]
		"money":
			var result:Array = bridge.money(role_id,data.amount,role.get(7,0),role.get(42,0))
			if result[1]:
				tips.append(ANSWERS[result[1]])
			return [762,result[0]] if result[0] else []
		"transfer","advertise":
			var worn:bool = data.action=="advertise" and data.get("item",{}).has("using")
			if worn:
				var expected:Dictionary = data.item
				if expected.db!=data.db or expected.role!=role_id or not preload("res://infra/network/driver/bag_modify.gd").current(expected,role):
					return []
			var source = rows if data.site==1 and not worn else role.get(27)
			if source is Array:
				for row in source:
					if not bridge.eligible(row,role_id,role.get(1,0),data.site,data.db,worn,data.get("key")):
						continue
					if data.action=="advertise":
						return advert(data,role_name,row,now)
					return [131,bridge.transfer(role_id,row)]
			tips.append("Vật phẩm không tồn tại!")
	return []
