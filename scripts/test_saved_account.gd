extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	const Prefill = preload("res://src/infra/content/account_prefill.gd")
	const Codec = preload("res://src/infra/content/legacy_bundle.gd")
	var unavailable := Prefill.new()
	var untouched := PackedByteArray([1,2,3])
	assert(unavailable.receive(untouched,false).is_empty() and unavailable.finished and not unavailable.consumed)
	assert(unavailable.receive(untouched,true).is_empty() and untouched.size()==3)
	var form = preload("res://src/ui/account/login/form.gd").new()
	root.add_child(form)
	var mask := PackedByteArray()
	mask.resize(Codec.KEY_LENGTH)
	mask.fill(0xaa)
	for i in 11:
		var row:Dictionary = JSON.parse_string(OS.read_string_from_stdin())
		var bytes := Marshalls.base64_to_raw(row.bytes)
		if bytes.size()>Codec.HEADER:
			var codec := Codec.new()
			assert(codec.open(bytes,mask) and codec.step(bytes.size()*4)==OK)
		var reader := Prefill.new()
		var fields := reader.receive(bytes,row.count!=-1)
		assert(reader.finished and reader.consumed==(row.count!=-1))
		assert(bytes.is_empty() or not reader.consumed)
		assert(reader.receive(untouched,true).is_empty() and untouched.size()==3)
		assert(fields.is_empty()==(row.done==0))
		form.display("guest",[])
		if fields:
			assert(fields.user=="u".repeat(maxi(0,int(row.count))))
			assert(fields.password==("ảo<&\"'" if row.count==2 else "x".repeat(4)))
			form.prefill(fields)
			assert(fields.is_empty() and not form.password.text.is_empty())
			assert(form.password.secret and form.drain().is_empty())
			form.display("authenticating",[])
			form.display("guest",[])
			assert(not form.password.text.is_empty())
			form.display("servers",[])
		assert(form.user.text.is_empty() and form.password.text.is_empty())
	form.free()
	print("PASS account prefill")
	quit()
