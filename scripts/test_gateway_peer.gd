extends SceneTree

const Wire = preload("res://infra/network/driver/wire.gd")
const Proto = preload("res://infra/network/driver/proto.gd")
const Link = preload("res://infra/network/driver/browser_link.gd")

func _initialize():
	verify.call_deferred()

func dto_count(payload:String) -> int:
	var rows = JSON.parse_string(payload)
	if not rows is Array:
		return -1
	for row in rows:
		var model:String = row.model
		var fields := Proto.initial(model)
		for i in row.fields.size():
			var value = row.fields[i]
			fields[i+1] = int(value) if fields[i+1] is int else value
		var wire := Marshalls.base64_to_raw(row.wire)
		var raw := Proto.unwrap(wire)
		if Proto.decode(model,raw)!=fields or Proto.encode(model,fields)!=raw:
			push_error("DTO byte mismatch: "+model)
			return -1
		if model=="client_verify_siddata" and Proto.verify(fields[1],fields[2],fields[3])!=raw:
			return -1
	return rows.size()

func verify():
	var config:Dictionary
	var page
	if OS.has_feature("web"):
		page = JavaScriptBridge.get_interface("window")
		page.dtoCount = dto_count(page.dtoSamples)
		while page.qaFrozen==null:
			await process_frame
		page.frozenPass = preload("windows_vectors.gd").check(page.qaFrozen)
		page.qaFrozen = null
		config = {"port":int(page.peerPort)}
	else:
		config = JSON.parse_string(OS.read_string_from_stdin())
	var port := int(config.port)
	var route := "127.0.0.1:%d"%port
	var link := Link.new()
	if page!=null:
		assert(link.configure(port,page.gatewayRoutes,page.gatewayTickets))
	else:
		link.channel.handshake_headers = PackedStringArray(["Origin: "+config.origin])
		assert(link.configure(port,{route:config.endpoint},{route:config.ticket}))
	config.clear()
	assert(link.open(port,Time.get_ticks_msec()))
	while link.state==Link.State.OPENING:
		assert(link.poll(Time.get_ticks_msec()))
		await process_frame
	assert(link.channel.get_selected_protocol()=="ktm")
	var fixture := "080112036261641a01742201782a0179".hex_decode()
	var dto = Proto.decode("login_rep",fixture)
	assert(dto[1]==1 and dto[2]=="bad" and Proto.encode("login_rep",dto)==fixture)
	var reader := Wire.new()
	assert(link.write(Wire.encode(106,"1",Time.get_ticks_msec()))==OK)
	var frames := []
	while frames.size()<2:
		assert(link.poll(Time.get_ticks_msec()))
		frames.append_array(reader.feed(link.read()))
		assert(not reader.failed)
		await process_frame
	assert(frames==[[100,"1:ok:0".to_utf8_buffer()],[106,"1".to_utf8_buffer()]])
	assert(reader.buffer.is_empty())
	var payload := PackedByteArray()
	payload.resize(65539)
	for i in payload.size():
		payload[i] = (i*47)&255
	assert(link.write(payload.slice(0,7))==OK)
	assert(link.write(payload.slice(7))==OK)
	var reply := PackedByteArray()
	while reply.size()<payload.size():
		assert(link.poll(Time.get_ticks_msec()))
		reply.append_array(link.read())
		await process_frame
	assert(reply==payload)
	assert(link.remote==route and link.last_send_ms>0)
	assert(Link.total_sent==12+payload.size() and Link.total_received==19+payload.size())
	link.close()
	assert(not link.open(port,Time.get_ticks_msec()))
	print("PASS gateway handshake and ordered bytes")
	if page!=null:
		page.peerResult = "pass"
	else:
		quit()
