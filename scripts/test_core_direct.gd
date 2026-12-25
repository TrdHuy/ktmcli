extends SceneTree

const Direct = preload("res://src/infra/network/driver/direct.gd")

const DirectOld = preload("../out/baseline/infra/network/driver/direct.gd")

func _initialize():
	for kind in Direct.WIDTH:
		var values := PackedInt32Array()
		values.resize(Direct.WIDTH[kind])
		for n in [0,-1,42,-2147483648,2147483647]:
			values.fill(n)
			var wire:PackedByteArray = Direct.write(kind,values)
			assert(wire==DirectOld.script_write(values))
			var framed := PackedByteArray([255])+wire+PackedByteArray([0])
			assert(Direct.read(kind,framed,1,wire.size())=={"values":values,"end":1+wire.size()})
			assert(Direct.read(kind,framed,-1,wire.size())==null)
			assert(Direct.read(kind,framed,1,wire.size()+2)==null)
		for raw in ["00","08","080180","0a00","5000","08ffffffffffffffffff00"]:
			var bytes:PackedByteArray = raw.hex_decode()
			assert(Direct.read(kind,bytes,0,bytes.size())==null)
		var repeated := PackedByteArray([8,3,8,1])
		var row:Dictionary = Direct.read(kind,repeated,0,4)
		assert(row.values[0]==1 and row.end==4)
	assert(Direct.write("allocate",PackedInt32Array([42]))==null)
	assert(Direct.read("unknown",PackedByteArray(),0,0)==null)
	print("PASS direct packets ","native")
	quit()
