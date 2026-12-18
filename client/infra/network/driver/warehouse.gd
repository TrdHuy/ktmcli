extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Wire = preload("res://infra/network/driver/wire.gd")
const Belongings = preload("res://infra/network/driver/belongings.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
var bridge := Core.create("warehouse",&"KtmStorage")
# Warehouse rows reuse the bag notifications decided by ktmcore protocol/storage.
var items := Core.create("warehouse",&"KtmInventory")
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
	var fields := text.split(":")
	# Values outside Int64 are rejected like the reference parser.
	var Integer = preload("res://infra/network/driver/roster.gd")
	var valid := fields.size()==2 and fields[0].is_valid_int() and fields[1].is_valid_int() \
		and Integer.fits_integer(fields[0],true) and Integer.fits_integer(fields[1],true)
	var original = fields[1].to_int() if valid else null
	if not bridge:
		return original
	var actual = bridge.value(text)
	if Core.mode("warehouse")=="native":
		return actual
	Core.check("warehouse","value "+text,actual,original)
	return original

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
	if not items:
		return Belongings.add(role,data)
	if Core.mode("warehouse")=="native":
		return items.add_item(role,data)
	var shadow := role.duplicate(true)
	var event:Dictionary = items.add_item(shadow,data)
	var original := Belongings.add(role,data)
	Core.check("warehouse","add",[event,shadow[27]],[original,role[27]])
	return original

func belongings_change(role:Dictionary,body:PackedByteArray) -> Dictionary:
	if not items:
		return Belongings.change(role,body)
	var native := Core.mode("warehouse")=="native"
	var shadow := role if native else role.duplicate(true)
	var event:Dictionary = items.change_item(shadow,body)
	if event:
		event.notice = NOTICES[event.notice]
	if native:
		return event
	var original := Belongings.change(role,body)
	Core.check("warehouse","change",[event,shadow[27]],[original,role[27]])
	return original

# 174 comes before the add (130) at the new site. Unity looks in the bag first.
func moved(character:Dictionary,body:PackedByteArray) -> Dictionary:
	var text := body.get_string_from_utf8()
	var event := {}
	if items and Core.mode("warehouse")=="native":
		event = items.remove_item(character,rows,text)
	else:
		var shadow := {27:character.get(27),1:rows}.duplicate(true)
		event = script_moved(character,text)
		if items:
			var actual:Dictionary = items.remove_item({27:shadow[27]},shadow[1],text)
			Core.check("warehouse","moved "+text,[actual,shadow[27],shadow[1]],[event,character.get(27),rows])
	if event and not event.bag:
		changed = true
	return event

func script_moved(character:Dictionary,text:String) -> Dictionary:
	var id = number(text)
	if id==null:
		return {}
	for list in [character.get(27),rows]:
		if list==null:
			continue
		for row in list:
			if row[1]==id:
				list.erase(row)
				row[9] = 0
				return {"row":row,"item":row[2],"amount":0,"bag":is_same(list,character.get(27))}
	return {}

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
	if not bridge:
		return script_request(data,role,role_id,role_name,tips,now)
	var notes := []
	var actual := core_request(data,role,role_id,role_name,notes,now)
	if Core.mode("warehouse")=="native":
		tips.append_array(notes)
		return actual
	var first := tips.size()
	var expected := script_request(data,role,role_id,role_name,tips,now)
	Core.check("warehouse","request "+str(data.action),[actual,notes],[expected,tips.slice(first)])
	return expected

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

func script_request(data:Dictionary,role:Dictionary,role_id:int,role_name:String,tips:Array,now:int) -> Array:
	match data.action:
		"sort":
			if role.get(27):
				return [244,str(role_id)]
		"money":
			var amount:int = data.amount
			if amount==0:
				return []
			if absi(amount)>role.get(7 if amount>0 else 42,0):
				tips.append(ANSWERS[-1 if amount>0 else -2])
				return []
			return [762,"%d:%d"%[role_id,amount]]
		"transfer","advertise":
			var worn:bool = data.action=="advertise" and data.get("item",{}).has("using")
			if worn:
				var expected:Dictionary = data.item
				if expected.db!=data.db or expected.role!=role_id or not preload("res://infra/network/driver/bag_modify.gd").current(expected,role):
					return []
			var source = rows if data.site==1 and not worn else role.get(27)
			if source is Array:
				for row in source:
					if row[1]!=data.db or row[7]!=data.site or row[9]<=0 or (row[3]>=0)!=worn:
						continue
					if data.has("key"):
						var key:Dictionary = data.key
						if key.owner!=role_id or role.get(1)!=role_id or key.site!=row[7] or key.db!=row[1]:
							continue
						if key.index!=row[11] or key.id!=row[2] or key.count!=row[9]:
							continue
					if data.action=="advertise":
						return advert(data,role_name,row,now)
					return [131,"%d:3:%d:%d:-1:%d:%d:-1:"%[role_id,row[1],row[2],1-data.site,row[9]]]
			tips.append("Vật phẩm không tồn tại!")
	return []
