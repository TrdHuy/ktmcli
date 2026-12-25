extends SceneTree

const Proto = preload("res://src/infra/network/driver/proto.gd")
const Welfare = preload("res://src/infra/network/driver/welfare.gd")
const Activity = preload("res://src/infra/network/driver/activity.gd")

func _initialize():
	var driver = Welfare.new()
	for flags in [1,2,3,0]:
		driver.request({"action":"open","kind":553},9)
		var packet = {1:[{1:1,2:2,3:"37,1|broken|38,2,3"}],3:true,4:2,5:flags}
		driver.receive(553,Proto.encode("total_day_login_series",packet),0,[])
		var update = driver.snapshot()
		# The first badge reads bit 0. The first claim reads the bit at its ID.
		assert(update.hint == ((flags & 1)==0))
		assert(update.rows[0].state == (1 if (flags & 2)==0 else 2))
		assert(update.rows[0].goods=="37,1|38,2")
		assert(driver.request({"action":"claim","kind":553,"id":1},9).is_empty()==bool(flags & 2))
	driver.request({"action":"open","kind":634},9)
	driver.receive(634,Proto.encode("level_up_gift_config",{1:[{1:16,2:4}],2:[8,0]}),4,[])
	var level = driver.snapshot()
	assert(not level.hint and level.rows[0].state==1)
	assert(Activity.received("0,1| 37, 2 |37,2147483648",1)==[true,37,2])
	assert(Activity.received("0,1| 37, 2 |37,2147483648",2)==[false,37,-1])
	print("PASS reward flags, position and ID, malformed items and claim eligibility")
	quit()
