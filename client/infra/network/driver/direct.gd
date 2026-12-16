extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const WIDTH := {"use_item":3,"allocate":5,"item_delta":8}

static var mode := str(ProjectSettings.get_setting("ktmcore/direct","script"))

static var cached:RefCounted

static func codec() -> RefCounted:
	if mode=="script":
		return null
	if cached:
		return cached
	if not ClassDB.class_exists(&"KtmProtobufCodec"):
		push_error("KTM_DIRECT missing extension")
		return null
	cached = ClassDB.instantiate(&"KtmProtobufCodec") as RefCounted
	return cached

# These three custom readers reject unknown fields, unlike normal contracts.
static func read(kind:String,data:PackedByteArray,offset:int,count:int):
	if not WIDTH.has(kind) or offset<0 or count<0 or offset>data.size() or count>data.size()-offset:
		return null
	var bridge := codec()
	if bridge:
		var decoded = bridge.read_direct(data,offset,count,WIDTH[kind])
		var candidate = null if decoded==null else {"values":decoded[0],"end":decoded[1]}
		if mode=="native":
			return candidate
		var expected = script_read(kind,data,offset,count)
		if candidate!=expected:
			push_error("KTM_DIRECT mismatch read")
		return expected
	return script_read(kind,data,offset,count)

static func script_read(kind:String,data:PackedByteArray,offset:int,count:int):
	var part := data.slice(offset,offset+count)
	var reader := Proto.new()
	var values := PackedInt32Array()
	values.resize(WIDTH[kind])
	while reader.cursor<count:
		var tag := reader.read_number(part)
		var index := (tag>>3)-1
		if reader.invalid or (tag&7)!=0 or index<0 or index>=values.size():
			return null
		var value := reader.read_number(part)
		if reader.invalid or value>0xffffffff or value< -2147483648:
			return null
		values[index] = (value<<32)>>32
	return {"values":values,"end":offset+reader.cursor}

static func write(kind:String,values:PackedInt32Array):
	if not WIDTH.has(kind) or WIDTH[kind]!=values.size():
		return null
	var bridge := codec()
	if bridge:
		var candidate = bridge.write_direct(values,WIDTH[kind])
		if mode=="native":
			return candidate
		var expected := script_write(values)
		if candidate!=expected:
			push_error("KTM_DIRECT mismatch write")
		return expected
	return script_write(values)

static func script_write(values:PackedInt32Array) -> PackedByteArray:
	var data := PackedByteArray()
	for i in values.size():
		Proto.append_member(data,i+1,"int",values[i])
	return data
