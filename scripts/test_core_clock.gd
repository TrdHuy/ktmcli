extends SceneTree

const Timing = preload("res://infra/network/driver/timing.gd")

func _initialize():
	var mode := str(ProjectSettings.get_setting("ktmcore/clock","script"))
	assert(mode in ["compare","native"])
	var timer := Timing.new(-12345)
	assert(timer.clock_bridge)
	const EPOCH_MS := 63082281600000
	assert(timer.verification_stamp(EPOCH_MS+5)==6)
	timer.enter(10)
	timer.sync_reply(7,"7:0:1500000",8000001)
	assert(timer.local_minus_server==2500001)
	timer.sync_reply(7,"7:0:1500000",8000001,false)
	assert(timer.local_minus_server==6500001)
	for body in ["7:0:1","8:1:2","7:6000001:2","7:1:2:bad","7:a:2","7:1:b","7:1:2:5999999",""]:
		timer.clock_reply(7,body.to_utf8_buffer(),6000000)
		assert(timer.local_minus_server==6500001)
	timer.clock_reply(7,"7:1:2".to_utf8_buffer(),6000000)
	assert(timer.local_minus_server==2999999)
	timer.clock_reply(7,"7:0:7:6000001".to_utf8_buffer(),6000000)
	assert(timer.local_minus_server==2999993)
	assert(timer.ready(613,2010))
	var resumed := Timing.new(timer.local_minus_server)
	assert(not resumed.ready(613,2010))
	assert(resumed.verification_stamp(EPOCH_MS+100)==-199)
	for cmd in [105,831,832]:
		for i in 256:
			var body := "7:%d:%d"%[i*12345,i*321]
			var now := i*2111
			var reference := Timing.new(resumed.local_minus_server)
			if cmd==831:
				resumed.clock_reply(7,body.to_utf8_buffer(),now)
				reference.script_periodic(7,body,now)
			else:
				resumed.sync_reply(7,body,now,cmd==105)
				reference.script_sync(7,body,now,cmd==105)
			assert(resumed.local_minus_server==reference.local_minus_server)
			assert(resumed.verification_stamp(EPOCH_MS+i)==reference.script_stamp(EPOCH_MS+i))
	print("PASS clock sync ",mode)
	quit()
