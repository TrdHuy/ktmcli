extends SceneTree

const Pulse = preload("res://infra/network/driver/pulse.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

func _initialize():
	var pulse := Pulse.new()
	if pulse.mode!="script":
		assert(pulse.bridge)
	assert(pulse.due(9,100).is_empty())
	for code in ["0","42","2147483647"]:
		assert(pulse.sign_in(code).is_empty())
		assert(pulse.due(-1,100).is_empty())
		for now in [100,60100,120100]:
			var expected := Proto.encode("scclient_heart",{1:9,2:int(code),4:now*10000})
			assert(pulse.due(9,now)==expected)
			assert(pulse.due(9,now+59999).is_empty())
		pulse.sync(9,Proto.encode("scclient_heart",{1:9,3:975}),1000)
		assert(pulse.delta==-25)
		pulse.sync(9,Proto.encode("scclient_heart",{1:8,3:1234}),1000)
		pulse.sync(9,PackedByteArray([128]),1000)
		assert(pulse.delta==-25)
	for invalid in ["-2","bad",""]:
		assert(not pulse.sign_in(invalid).is_empty())
		assert(pulse.delta==0 and pulse.token==-1 and pulse.due(9,500000).is_empty())
	pulse.token = 45
	assert(not pulse.due(9,100).is_empty())
	pulse.reset()
	assert(pulse.due(9,60000).is_empty())
	print("PASS heartbeat ",pulse.mode)
	quit()
