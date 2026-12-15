extends SceneTree

func _initialize():
	call_deferred("verify")

func verify():
	const Prefill = preload("res://infra/content/account_prefill.gd")
	const Codec = preload("res://infra/content/legacy_bundle.gd")
	var form = preload("res://ui/account/login/form.gd").new()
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
		var fields := Prefill.consume(bytes)
		assert(bytes.is_empty())
		assert(fields.is_empty()==(row.done==0))
		form.display("guest",[])
		if fields:
			assert(fields.user=="u".repeat(maxi(0,int(row.count))))
			assert(fields.password==("ảo<&\"'" if row.count==2 else "x".repeat(4)))
			form.user.text = fields.user
			form.password.text = fields.password
			fields.clear()
			assert(form.password.secret and form.drain().is_empty())
			form.display("authenticating",[])
			form.display("guest",[])
			assert(not form.password.text.is_empty())
			form.display("servers",[])
		assert(form.user.text.is_empty() and form.password.text.is_empty())
	form.free()
	print("PASS account prefill")
	quit()
