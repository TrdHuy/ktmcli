extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const WIDTH := {"use_item":3,"allocate":5,"item_delta":8}

static var codec := KtmProtobufCodec.new()

# These three custom readers reject unknown fields, unlike normal contracts.
static func read(kind:String,data:PackedByteArray,offset:int,count:int):
	if not WIDTH.has(kind) or offset<0 or count<0 or offset>data.size() or count>data.size()-offset:
		return null
	var decoded = codec.read_direct(data,offset,count,WIDTH[kind])
	return null if decoded==null else {"values":decoded[0],"end":decoded[1]}

static func write(kind:String,values:PackedInt32Array):
	if not WIDTH.has(kind) or WIDTH[kind]!=values.size():
		return null
	return codec.write_direct(values,WIDTH[kind])
