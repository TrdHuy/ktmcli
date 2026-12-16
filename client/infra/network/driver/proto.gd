extends RefCounted

const DateTicks = preload("res://infra/network/driver/date_ticks.gd")
const Layouts = preload("res://infra/network/driver/layouts.gd")
static var mode := str(ProjectSettings.get_setting("ktmcore/typed","script"))
static var typed_codec:RefCounted

static func codec() -> RefCounted:
	if mode=="script":
		return null
	if not typed_codec:
		if not ClassDB.class_exists(&"KtmProtobufCodec"):
			push_error("KTM_MESSAGES missing extension")
			return null
		var candidate = ClassDB.instantiate(&"KtmProtobufCodec")
		if not candidate.configure(Layouts.TYPES,Layouts.INITIAL):
			push_error("KTM_MESSAGES invalid schema")
			return null
		typed_codec = candidate
	return typed_codec

static func varint(n: int) -> PackedByteArray:
	var result := PackedByteArray()
	# Negative protobuf int64 values use ten bytes, without zigzag.
	if n < 0:
		for i in 9:
			result.append((n & 127) | 128)
			n >>= 7
		result.append(1)
		return result
	while n >= 128:
		result.append((n & 127) | 128)
		n >>= 7
	result.append(n)
	return result

static func verify(sid: String, timestamp: int, digest: String) -> PackedByteArray:
	return encode("client_verify_siddata",{1:sid,2:timestamp,3:digest})

var cursor := 0
var invalid := false

func read_number(data: PackedByteArray) -> int:
	var value := 0
	for shift in range(0,64,7):
		if cursor >= data.size():
			break
		var b := data[cursor]
		cursor += 1
		if shift == 63 and b > 1:
			break
		value |= (b & 127) << shift
		if b < 128:
			return value
	invalid = true
	return 0

# Compression is an envelope, never a property of embedded messages.
static func unwrap(data:PackedByteArray) -> PackedByteArray:
	if data.size()>2 and data[0]==0x78 and (data[0]*256+data[1])%31==0:
		return data.decompress_dynamic(4194304,FileAccess.COMPRESSION_DEFLATE)
	return data

func read_value(data:PackedByteArray,wire:int):
	match wire:
		0: return read_number(data)
		1,5:
			var width := 8 if wire==1 else 4
			if width<=data.size()-cursor:
				cursor += width
				return data.slice(cursor-width,cursor)
		2:
			var length := read_number(data)
			if length>=0 and length<=data.size()-cursor and not invalid:
				cursor += length
				return data.slice(cursor-length,cursor)
	invalid = true
	return null

# Untyped view for the partial role snapshot and the SDK checks.
func fields(payload:PackedByteArray) -> Dictionary:
	var data := unwrap(payload)
	var values := {}
	cursor = 0
	invalid = false
	while cursor < data.size():
		var tag := read_number(data)
		if invalid or tag<8 or tag>0xffffffff:
			return {}
		var value = read_value(data,tag&7)
		if invalid:
			return {}
		if (tag&7) in [0,2]:
			values[tag>>3] = value
	return values

static func initial(name:String) -> Dictionary:
	var result:Dictionary = Layouts.INITIAL.get(name,{}).duplicate(true)
	var index := 0
	for kind in Layouts.TYPES[name].split(" "):
		index += 1
		if result.has(index):
			if Layouts.TYPES.has(kind):
				result[index] = initial(kind)
			continue
		match kind:
			"-": continue
			"date","int","short","long","uint": result[index] = 0
			"bool": result[index] = false
			"float","double": result[index] = 0.0
			_: result[index] = null
	return result

static func wire_type(kind:String) -> int:
	match kind:
		"int","short","long","uint","bool": return 0
		"float": return 5
		"double": return 1
	return 2

static func scalar_value(kind:String,wire:int,value):
	if wire_type(kind)!=wire:
		return null
	match kind:
		"int": return (value<<32)>>32
		"uint": return value&0xffffffff
		"short": return (value<<48)>>48
		"long","bytes": return value
		"bool": return value!=0
		"float": return value.decode_float(0)
		"double": return value.decode_double(0)
		"date":
			var parts = parse(PackedStringArray(["long","int"]),{1:0,2:0},value)
			return null if parts==null else DateTicks.from_fields(parts)
		"text": return value.get_string_from_utf8()
	return decode(kind,value)

static func decode(name:String,data:PackedByteArray,required:Array=[]):
	if not Layouts.TYPES.has(name):
		return null
	var native := codec()
	if native:
		var actual = native.decode_message(name,data,required)
		if mode=="native":
			return actual
		var expected = script_decode(name,data,required)
		if actual!=expected:
			push_error("KTM_MESSAGES mismatch decode "+name)
		return expected
	return script_decode(name,data,required)

static func script_decode(name:String,data:PackedByteArray,required:Array=[]):
	return parse(Layouts.TYPES[name].split(" "),initial(name),data,required)

static func parse(types:PackedStringArray,result:Dictionary,data:PackedByteArray,required:Array=[]):
	var missing := required.duplicate()
	var reader := new()
	while reader.cursor<data.size():
		var tag := reader.read_number(data)
		var index := tag>>3
		if reader.invalid or index<=0 or tag>0xffffffff:
			return null
		var wire := tag&7
		var raw = reader.read_value(data,wire)
		if reader.invalid:
			return null
		if index>types.size() or types[index-1]=="-":
			continue
		if not missing.is_empty():
			missing.erase(index)
		var kind := types[index-1]
		if kind.begins_with("%"):
			if wire!=2:
				return null
			# A dictionary of lists keeps its key after removing the last item.
			var repeated_value := kind.begins_with("%*")
			var entry = parse(PackedStringArray(["int",kind.substr(1)]),{1:0,2:[] if repeated_value else null},raw,[1] if repeated_value else [])
			if entry==null or entry[2]==null:
				return null
			if result[index]==null:
				result[index] = {}
			result[index][entry[1]] = entry[2]
			continue
		var repeated := kind.begins_with("*")
		var value = scalar_value(kind.trim_prefix("*"),wire,raw)
		if value==null:
			return null
		if repeated:
			if result[index]==null:
				result[index] = []
			result[index].append(value)
		else:
			result[index] = value
	return result if missing.is_empty() else null

static func append_value(data:PackedByteArray,index:int,kind:String,value,required:bool=false):
	var wire := wire_type(kind)
	if value==null or (not required and wire!=2 and not value):
		return
	data.append_array(varint((index<<3)|wire))
	if wire==0:
		data.append_array(varint(int(value)))
	elif wire==2:
		var bytes:PackedByteArray
		match kind:
			"text": bytes = value.to_utf8_buffer()
			"bytes": bytes = value
			"date":
				var parts := DateTicks.to_fields(value)
				append_value(bytes,1,"long",parts[0])
				append_value(bytes,2,"int",parts[1])
			_: bytes = encode(kind,value)
		data.append_array(varint(bytes.size()))
		data.append_array(bytes)
	else:
		var start := data.size()
		if wire==5:
			data.resize(start+4)
			data.encode_float(start,value)
		else:
			data.resize(start+8)
			data.encode_double(start,value)

static func encode(name:String,values:Dictionary) -> PackedByteArray:
	var native := codec()
	if native:
		var actual = native.encode_message(name,values)
		# Host records may carry string-keyed view metadata outside the schema.
		# Preserve existing encoding for values the binding cannot represent.
		if actual!=null:
			if mode=="native":
				return actual
			var expected := script_encode(name,values)
			if actual!=expected:
				push_error("KTM_MESSAGES mismatch encode "+name)
			return expected
	return script_encode(name,values)

static func script_encode(name:String,values:Dictionary) -> PackedByteArray:
	var data := PackedByteArray()
	var index := 0
	for kind in Layouts.TYPES[name].split(" "):
		index += 1
		var value = values.get(index)
		if value==null or kind=="-":
			continue
		if kind.begins_with("*"):
			for item in value:
				append_value(data,index,kind.substr(1),item,true)
		elif kind.begins_with("%"):
			for key in value:
				var pair := PackedByteArray()
				append_value(pair,1,"int",key,true)
				if kind.begins_with("%*"):
					for item in value[key]:
						append_value(pair,2,kind.substr(2),item,true)
				else:
					append_value(pair,2,kind.substr(1),value[key],true)
				append_value(data,index,"bytes",pair)
		else:
			append_value(data,index,kind,value)
	return data

static func dictionary_header(index:int) -> int:
	return (index<<3)|2

static func append_member(data:PackedByteArray,index:int,kind:String,value,omit:=true,fallback=0):
	if kind=="text" or not omit or value!=fallback:
		append_value(data,index,kind,value,true)

static func field_size(index:int,kind:String,value,include_tag:=true,omit:=true,fallback=0) -> int:
	var data := PackedByteArray()
	append_member(data,index,kind,value,omit,fallback)
	if data.is_empty():
		return 0
	# The custom Unity estimator budgets at most two bytes even for larger tags.
	var header := (1 if index<=15 else 2) if include_tag else 0
	return data.size()-varint((index<<3)|wire_type(kind)).size()+header
