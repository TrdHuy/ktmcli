extends RefCounted

static func check(driver,ui):
	var timer = driver.timing
	timer.enter(0)
	assert(timer.sample(9,2000,5000)=="9:0:0")
	for now in range(4000,12001,2000):
		assert(timer.sample(9,now,now+3000).is_empty())
	assert(timer.waiting==6 and timer.label(11999)==-1 and timer.label(12000)==9999)
	# A normal game packet resets the disconnect counter, but does not
	# acknowledge the active check or replace its original timestamp.
	timer.received(112,12002)
	assert(timer.waiting==0 and timer.label(12002)==9999)
	assert(timer.sample(9,14000,17030).is_empty())
	timer.received(613,14101)
	assert(timer.label(14101)==12101)
	assert(timer.sample(9,16000,19060)=="9:2000:2030")
	driver.active = true
	driver.ingest(PackedByteArray([5,0,0,0,101,2,49,58,49]))
	assert(timer.samples==1 and timer.started.has(613))
	driver.ingest(PackedByteArray([3,0,0,0,101,2,49]))
	assert(timer.samples==2 and not timer.started.has(613))
	timer.enter(0)
	for now in range(2000,22001,2000):
		timer.sample(9,now,now)
	assert(timer.waiting==11)
	ui.network_info(9999,1,55.6,75)
	assert(ui.network.caption.text.begins_with("Ping: 9999ms | FPS: 55.6 | "))
	assert(ui.network.battery.value==75)
	ui.network_info(9999,1,31.4,70)
	assert(ui.network.caption.text.contains("FPS: 31.4") and ui.network.battery.value==70)
	ui.network_info(299,2,60.0,66)
	ui.network_info(299,2,42.0,53)
	assert(ui.network.caption.text.contains("FPS: 60.0") and ui.network.battery.value==66)
	ui.network_info(299,3,42.0,53)
	assert(ui.network.caption.text.contains("FPS: 42.0") and ui.network.battery.value==53)
	driver.free()
	print("PASS outstanding check, delayed reply, disconnect counter and battery")
