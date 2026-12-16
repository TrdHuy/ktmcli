extends RefCounted

static func check(path:String,driver,tasks) -> int:
	var rows := {}
	for i in range(1,13):
		rows[str(i)] = {"TaskClass":i%3,"PrevTask":i-3}
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		# A new session must not inherit social, trade or scene state.
		driver.team.members[1] = {}
		driver.peers[2] = {}
		driver.bots[3] = {}
		driver.population.monsters[4] = {}
		driver.friends.requests[5] = {}
		driver.friends.contacts[6] = {}
		driver.mail.letters[7] = {}
		driver.trade.ticket = 8
		driver.trade.sheet = {1:9}
		driver.stalls.mine = {1:10}
		driver.stalls.other = {1:11}
		driver.warehouse.rows.append({1:12})
		driver.transfer = true
		driver.drop()
		assert(row.blank and not driver.transfer and not driver.team.members)
		assert(not driver.peers and not driver.bots and not driver.population.monsters)
		assert(not driver.friends.requests and not driver.friends.contacts and not driver.mail.letters)
		assert(driver.trade.ticket==-1 and not driver.trade.sheet and not driver.warehouse.rows)
		assert(not driver.stalls.mine and not driver.stalls.other)
		assert(row.empty and driver.uid=="" and not driver.active and driver.character.is_empty())
		assert(driver.role_name=="" and not driver.map_id and driver.spawn==Vector2.ZERO)
		driver.server_id = int(row.selected)
		assert(driver.server_id==row.server)
		driver.role_name = "Leader"
		driver.uid = "fixture"
		driver.character = {1:123}
		driver.map_id = 6
		driver.spawn = Vector2(100,500)
		driver.active = true
		var history := []
		for item in row.history:
			history.append({1:int(item[0]),2:int(item[1])})
		tasks.start(rows,[],history)
		var done:Array = tasks.completed.keys()
		done.sort()
		assert(done==row.data.map(func(v): return int(v)) and tasks.latest.values()==row.first.map(func(v): return int(v)),str([count,row,done,tasks.latest]))
		count+=1
	var avatar:Dictionary = driver.character
	driver.interrupted()
	assert(not driver.active and is_same(driver.character,avatar) and driver.character[1]==123)
	assert(driver.role_name=="Leader" and driver.map_id==6 and driver.spawn==Vector2(100,500))
	driver.drop()
	assert(driver.role_name=="" and driver.character.is_empty() and driver.resume_state.is_empty())
	driver.free()
	return count
