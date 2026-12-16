extends RefCounted

static func run(transport,wire,prayer):
	var driver = transport.new()
	driver.active = true
	driver.role_id = 9
	driver.character = {1:9}
	# The prayer result is an exact key. It is not the wheel's stop position.
	var packet = wire.frame(50135,"0::0:1:5")+wire.frame(50135,"1:3:4:1_4_0_0_0:1:0:4")
	packet += wire.frame(50135,"2:4")
	driver.ingest(packet.slice(0,8))
	assert(not driver.boards)
	driver.ingest(packet.slice(8))
	assert(driver.boards.size()==3)
	var opening = driver.boards[0][1]
	assert(opening.key=="" and opening.start and not opening.claim and opening.left==5)
	var spin = driver.boards[1][1]
	assert(spin.key=="1_4_0_0_0" and spin.stop==4 and spin.claim and not spin.start)
	var clear = driver.boards[2][1]
	assert(clear.key=="" and clear.start and not clear.claim and clear.left==4)
	var entry := {"Result":"1_4_0_0_0","PrayWord":"First","PrayThing":"Note","Items":[],"Buffs":[]}
	var final := entry.merged({"PrayWord":"Final","Buffs":[{"Key":9,"Value":2}],"Items":[{"Key":21,"Value":3}]},true)
	var table := [entry,final,entry.merged({"Result":"1_4"},true)]
	var details = prayer.describe(spin,table,{"9":{"Name":"Leaf"}},{"21":{"Name":"Tea"}})
	assert(details.word=="Final" and details.thing=="Note" and details.buffs=="Leaf (Cấp 2)")
	assert(details.awards.size()==1 and details.awards[0].count==3)
	assert(prayer.describe(clear,table,{},{}).word.is_empty())
	assert(prayer.describe(spin,[entry],{},{}).word=="First")
	driver.boards.clear()
	driver.ingest(wire.frame(50135,"1:3:4")+wire.frame(50072,"1:1:3:1200:18:2:1:1:0:0:3200000000:1"))
	assert(driver.boards.size()==1 and driver.boards[0][0]==50072)
	var turn = driver.boards[0][1]
	assert(turn.pos==3 and turn.ms==1200 and turn.count==18 and turn.stage==2)
	assert(turn.storage==3200000000 and turn.first and turn.enabled==[false,true,true,false])
	driver.free()
	print("PASS 50135 exact result, duplicate key, reload, reset, 50072 independent 64-bit reward")
