extends SceneTree

# The real session owns selection and side effects. Only network IO and time
# are replaced here. All data comes from synthetic role and clock packets.
class Session extends "res://infra/network/driver/session.gd":
	var commands := []
	var sends := []
	var reject := 0
	var stale := 0
	var compressed := false
	var wall_reads := 0

	func protocol_ms() -> int:
		wall_reads += 1
		return 200+wall_reads

	func request(command:int,body:String) -> PackedByteArray:
		commands.append(command)
		if stale==command:
			drop()
		match command:
			104:
				assert(body=="u:19:dev7:demo")
				var bytes := Proto.encode("role_data",{1:20 if reject==104 else 19,2:"Test",
					12:0 if reject==12 else 6,13:70,14:30,26:[{1:8,2:2}],27:[{1:7,2:3}]})
				return bytes.compress(FileAccess.COMPRESSION_DEFLATE) if compressed else bytes
			105:
				assert(body=="19:2010000")
				return ("20:2010000:2000000" if reject==105 else "19:2010000:2000000").to_utf8_buffer()
			106:
				assert(body=="19")
				return ("20" if reject==106 else "19").to_utf8_buffer()
		assert(false)
		return []

	func send_text(command:int,body:String) -> bool:
		sends.append(command)
		if command==688:
			assert(body=="19:platform")
		if command==124:
			assert(body.is_empty())
		return command!=reject

func _initialize():
	var mode := str(ProjectSettings.get_setting("ktmcore/entry","script"))
	var total := 0
	for compressed in [false,true]:
		for reject in [0,104,12,105,106,688,124,50015]:
			var d := Session.new()
			d.uid = "u"
			d.role_id = 19
			d.device_fields = ["demo","platform"]
			d.device = "dev7"
			d.compressed = compressed
			d.reject = reject
			var joined := await d.enter()
			assert(joined==(reject not in [104,12,105]))
			if joined:
				assert(d.character[27][0][1]==7 and d.task_events[0].tasks[0][1]==8)
				assert(d.map_id==6 and d.spawn==Vector2(70,30) and d.role_name=="Test")
				assert(d.wall_reads==2)
				assert(await d.begin_play()==(reject==0))
			assert(d.commands==([104] if reject in [104,12] else [104,105] if reject==105 else [104,105,106]))
			assert(d.active==(reject in [0,688,124,50015]))
			if d.active:
				assert(d.sends==([688] if reject==688 else [688,124] if reject==124 else [688,124,50015]))
				assert(d.preferences.needs_save==(reject!=0))
			else:
				assert(d.sends.is_empty())
			if reject==0:
				d.sends.clear()
				d.conversion.cancel_exchange = [172,"cancel"]
				assert(await d.begin_play() and d.sends==[688,172,124])
				d.sends.clear()
				d.transfer = true
				assert(await d.begin_play() and not d.active and d.sends.is_empty())
				d.route.pending = true
				assert(not await d.begin_play() and not d.active and d.sends.is_empty())
				d.transfer = false
				assert(await d.begin_play() and d.active and d.sends.is_empty())
			d.free()
			total += 1
	for stale in [104,105,106]:
		var d := Session.new()
		d.uid = "u"
		d.role_id = 19
		d.device_fields = ["demo","platform"]
		d.device = "dev7"
		d.stale = stale
		var joined := await d.enter()
		assert(joined==(stale==106))
		if joined:
			assert(not await d.begin_play())
		assert(d.character.is_empty() and d.sends.is_empty() and not d.active)
		d.free()
		total += 1
	print("PASS role entry ",mode," ",total)
	quit()
