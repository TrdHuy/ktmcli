extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const WIDTH := {"use_item":3,"allocate":5,"item_delta":8}

# These three custom readers reject unknown fields, unlike normal contracts.
static func read(kind:String,data:PackedByteArray,offset:int,count:int):
	if not WIDTH.has(kind) or offset<0 or count<0 or offset>data.size() or count>data.size()-offset:
		return null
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
	var data := PackedByteArray()
	for i in values.size():
		Proto.append_member(data,i+1,"int",values[i])
	return data
