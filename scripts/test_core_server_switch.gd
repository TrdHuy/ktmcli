extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Session = preload("res://infra/network/session.gd")
const Cases = preload("res://tests/server_switch.gd")
const Frames = preload("res://tests/social_wire.gd")

# No transport, timer or credential store. Exercise the actual resume coroutine.
class Mock extends Driver:
	var ports := []
	var pauses := []
	var requests := []
	var replies := {}
	var redirect := false
	var cancel_transfer := false

	func wait_redirect(milliseconds:int):
		pauses.append(milliseconds)
		if cancel_transfer:
			drop()

	func connect_local(port:int) -> bool:
		ports.append(port)
		return true

	func request(command:int,body:String) -> PackedByteArray:
		requests.append([command,body])
		if redirect and command==100:
			redirect = false
			return "-11007:::".to_utf8_buffer()
		return replies.get(command,PackedByteArray())

func _initialize():
	verify.call_deferred()

func verify():
	await Cases.run(root,Session,Mock,Frames)
	var d := Mock.new()
	Cases.login(d)
	var raw := Cases.transfer(d)
	for bad in [0,65536,"1111",true,null,1.5,NAN,INF]:
		var settings := d.settings.merged({"game_port":bad},true)
		assert(not d.route.receive(raw,9,settings) and d.route.local_port(settings)==0)
	for bad in ["127.00.0.1","127.0.0.01","127.0.0.256","1.2.3","::1"]:
		var settings := d.settings.merged({"cross_forwards":{bad+":8111":2222}},true)
		assert(not d.route.receive(Cases.transfer(d,{8:bad}),9,settings))
	assert(d.route.receive(raw.compress(FileAccess.COMPRESSION_DEFLATE),9,d.settings))
	assert(not d.route.receive(PackedByteArray(),9,d.settings))
	d.route.pending = false
	assert(d.route.target.endpoint==Cases.KEY and d.route.target.role==9)
	assert(d.route.local_port(d.settings)==2222)
	d.ingest(Frames.frame(14000,PackedByteArray([16,0]))+Frames.frame(50002,"stale"))
	assert(not d.tips and d.route.pending and not d.route.target)
	d.route.pending = false
	d.ingest(Frames.frame(50002,"fresh"))
	assert(d.tips==["fresh"])
	assert(d.route.receive(raw,9,d.settings))
	d.interrupted()
	d.resume_state.role = 8
	assert(not await d.resume_role() and not d.ports and not d.requests)
	d.resume_state.role = 9
	d.replies[100] = "-11007".to_utf8_buffer()
	assert(not await d.resume_role())
	assert(d.pauses==[2500] and d.ports==[2222,1111] and d.requests.size()==2)
	assert(not d.resume_state and not d.route.target)
	d.free()
	for code in ["","-2","-11006","-1","invalid","-11007"]:
		d = Mock.new()
		Cases.login(d)
		d.interrupted()
		d.replies[100] = code.to_utf8_buffer()
		assert(not await d.resume_role())
		assert(d.ports==[1111] and d.requests.size()==1 and not d.pauses)
		assert(d.resume_state.is_empty()==(code not in ["","-2","-11006"]))
		d.free()
	check_direct()
	print("PASS server switch driver ",ProjectSettings.get_setting("ktmcore/server_switch","script"))
	quit()

# Command 14000 carries an address. It is followed only with direct_servers,
# and a configured forward keeps priority over it.
func check_direct():
	var d := Mock.new()
	Cases.login(d)
	var raw := Cases.transfer(d)
	d.settings = {"game_port":1111,"game_host":"home.example.vn"}
	assert(not d.route.receive(raw,9,d.settings) and d.peer_host()=="home.example.vn")
	d.settings.server_host = "10.9.9.9"
	assert(d.peer_host()=="10.9.9.9")
	for off in [false,null,1,"true"]:
		assert(not d.route.receive(raw,9,d.settings.merged({"direct_servers":off})))
	d.settings.direct_servers = true
	assert(d.route.receive(raw,9,d.settings))
	assert(d.route.local_port(d.settings)==8111 and d.peer_host()==Cases.HOST)
	d.settings.cross_forwards = {Cases.KEY:2222}
	assert(d.route.local_port(d.settings)==2222 and d.peer_host()=="10.9.9.9")
	d.route.pending = false
	assert(d.route.receive(PackedByteArray(),9,d.settings) and d.peer_host()=="10.9.9.9")
	d.free()
