extends SceneTree

const Driver = preload("res://src/infra/network/driver.gd")
const Session = preload("res://src/infra/network/session.gd")
const Events = preload("res://src/infra/network/special_events.gd")
const Proto = preload("res://src/infra/network/proto.gd")
const Frames = preload("res://tests/social_wire.gd")

class Sink extends Driver:
	var sent := []
	func send_text(command:int,text:String) -> bool:
		sent.append([command,text])
		return true

func _initialize():
	verify.call_deferred()

func verify():
	var host := Session.new()
	var d := Sink.new()
	host.driver.free()
	host.driver = d
	d.role_id = 9
	d.active = true
	d.character = {1:9,5:20}
	await host.perform("rounds",{"action":0})
	assert(not d.sent)
	host.phase = "playing"
	for op in ["rounds","shells","draw","prayer","standings"]:
		for id in [-1,0,1,2,3,4,5,20,21,50]:
			var order := {"action":id,"bet":7,"method":2,"event":id}
			var expected := Events.request(op,order)
			await host.perform(op,order)
			assert(d.sent==([expected] if expected else []))
			d.sent.clear()
	for item in [[50072,"0:1:7:1:2:3:1:0:1:0"],[50095,"0:2_4"],[50135,"2:1"],[50154,[3,1,2]],[50154,[3]],[50154,[4]],[50154,[]],[50072,"!"]]:
		var packet:PackedByteArray = Proto.encode("g2_c_lucky_circle",{3:item[1]}) if item[0]==50154 else item[1].to_utf8_buffer()
		var expected := []
		var tips := []
		Events.receive(item[0],packet,expected,tips)
		d.ingest(Frames.frame(item[0],packet))
		assert(expected==d.boards and tips==d.tips)
		d.boards.clear()
		d.tips.clear()
	var team := PackedByteArray()
	Proto.append_value(team,1,"team_battle_info",{1:1,2:"Đội",3:{1:"A",2:"B"},4:621355968000000001},true)
	var rankings := {
		26:team,
		50064:Proto.encode("song_jin_battle_ranking_info",{1:[{1:1,2:"X"}],2:"A",3:"B"}),
		50081:Proto.encode("faction_pvp_ranking_info",{1:[{1:2,2:"Y"}],4:5}),
		50124:Proto.encode("guild_war_report",{1:{1:7},2:[{1:"Bang",2:3}],3:[{1:"A",2:5}]})}
	for code in rankings:
		for packet in [rankings[code],rankings[code].compress(FileAccess.COMPRESSION_DEFLATE),PackedByteArray(),PackedByteArray([0])]:
			var expected := []
			var tips := []
			Events.receive(code,packet,expected,tips)
			d.ingest(Frames.frame(code,packet))
			assert(expected==d.boards and tips==d.tips)
			if packet.size()>1:
				assert(expected.size()==1)
			d.boards.clear()
			d.tips.clear()
	var rewards := [{1:37,2:1}]
	var gifts := [{1:1,2:1,3:"37,1"}]
	var payloads := {
		541:Proto.encode("every_day_on_line_event",{2:true,3:[{1:1,2:300,3:rewards}],4:301}),
		543:Proto.encode("seven_days_login",{1:[{1:rewards,2:14,3:1}],3:true,4:2}),
		553:Proto.encode("total_day_login_series",{1:gifts,3:true,4:4,5:0}),
		634:Proto.encode("level_up_gift_config",{1:gifts,2:[0]}),
		637:Proto.encode("rechage_acitivty",{3:{1:rewards,4:"1:0"}}),
		850:Proto.encode("yue_ka_data",{1:true,2:1,3:"0",4:9,5:{1:[{1:1,2:"37,5"}]}})}
	var book = d.welfare
	for code in payloads:
		for repeat in 2:
			await host.perform("welfare",{"action":"open","kind":code})
		assert(d.sent==[[code,"9"]])
		d.sent.clear()
	for code in [850,634,541,553,637,543]:
		book.receive(code,payloads[code],20,d.tips,1000)
	assert(book.waiting==0 and book.replied==850)
	var frame:Dictionary = book.snapshot(1000,0.0)
	assert(frame.updates.map(func(row):return row.kind)==payloads.keys())
	assert(not book.snapshot(1000,0.0) and not d.tips)
	for code in payloads:
		var order := {"action":"claim","kind":code,"id":-1 if code==637 else 1,"activity":1}
		await host.perform("welfare",order)
		if code==850:
			await host.perform("welfare",order)
		var body := "9" if code in [541,543] else ("9:1:-1" if code==637 else "9:1")
		assert(d.sent==[[code+1,body]])
		d.sent.clear()
	for response in [[542,"0:1:1:310:37,2"],[544,"0:1:1:2:37,1"],[554,"0:1:1"],[635,"1:1"],[638,"0:1:2"],[851,"1:0"]]:
		book.receive(response[0],response[1].to_utf8_buffer(),21,d.tips,1000)
	frame = book.snapshot(1000,3.0)
	assert(frame.updates.size()==6 and frame.updates[0].rolling and frame.updates[1].rolling)
	assert(frame.updates[3].record==21)
	for tab in frame.updates.slice(2):
		assert(tab.rows[0].state==2)
	assert(not book.request({"action":"claim","kind":541},9))
	assert(not book.snapshot(99999,0.0) and not book.snapshot(99999,6.99))
	frame = book.snapshot(99999,0.01)
	assert(frame.updates.size()==2 and not frame.updates[0].rolling and not frame.updates[1].rolling)
	assert(not book.snapshot(99999,7.0))
	for response in [[554,"0:1:-3"],[635,"-101:1"],[638,"-20:1:x"]]:
		book.receive(response[0],response[1].to_utf8_buffer(),21,d.tips)
	assert(d.tips.size()==3 and book.snapshot()=={"updates":[{"kind":553,"refused":1},{"kind":634,"refused":1}],"kind":634} and not book.snapshot())
	book.receive(850,PackedByteArray([255]),21,d.tips)
	assert(book.snapshot().empty_month and not book.request({"action":"buy","kind":850},9))
	book.receive(541,PackedByteArray([255]),21,d.tips)
	assert(book.snapshot().dismiss and not book.tabs)
	book.receive(541,payloads[541],20,d.tips)
	assert(not book.snapshot())
	assert(book.request({"action":"open","kind":637},9)==[637,"9"])
	book.receive(637,Proto.encode("rechage_acitivty",{1:{2:"0:bad"}}),20,d.tips)
	assert(book.snapshot().dismiss and not book.tabs)
	assert(book.request({"action":"open","kind":634},9)==[634,"9"])
	book.receive(635,"1:1".to_utf8_buffer(),20,d.tips)
	assert(book.snapshot().record==20)
	book.receive(634,payloads[634],20,d.tips)
	book.receive(635,"1:1".to_utf8_buffer(),21,d.tips)
	assert(book.snapshot().rows[0].state==2)
	book.request({"action":"close"},9)
	assert(book.request({"action":"open","kind":541},9)==[541,"9"])
	book.receive(541,payloads[541],20,d.tips,0)
	book.receive(542,"0:1:1:310:37,2".to_utf8_buffer(),20,d.tips,100)
	assert(book.snapshot(7099).rolling)
	assert(not book.snapshot(7100).rolling)
	d.drop()
	assert(not book.tabs and not book.snapshot() and not d.sent)
	d.free()
	host.free()
	print("PASS welfare driver ","native")
	quit()
