extends RefCounted

static func check(Proto,row:Dictionary,expected:PackedByteArray):
	var data := PackedByteArray()
	var size := 0
	var payload := 0
	var value := int(row.number)
	var fallback := int(row.fallback)
	var tag := int(row.tag)
	var reader = Proto.new()
	for kind in ["int","long","double"]:
		Proto.append_member(data,tag,kind,value,row.omit,fallback)
		size += Proto.field_size(tag,kind,value,true,row.omit,fallback)
		payload += Proto.field_size(tag,kind,value,false,row.omit,fallback)
		if not expected.is_empty():
			var key:int = reader.read_number(expected)
			assert(key>>3==tag)
			var raw = reader.read_value(expected,key&7)
			assert(not reader.invalid and Proto.scalar_value(kind,key&7,raw)==value)
		tag += 1
	assert(reader.cursor==expected.size() and data==expected)
	assert(size==row.size and payload==row.payload)

static func invalid_input(Proto):
	for kind in ["int","long","double","text"]:
		for wire in [0,1,2,5]:
			if wire!=Proto.wire_type(kind):
				assert(Proto.scalar_value(kind,wire,0)==null)
	for malformed in [[0,"80"],[0,"ffffffffffffffffff02"],[1,"010203"],[2,"036162"]]:
		var reader = Proto.new()
		reader.read_value(malformed[1].hex_decode(),malformed[0])
		assert(reader.invalid)
