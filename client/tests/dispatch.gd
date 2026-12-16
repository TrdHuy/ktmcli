extends RefCounted

# Exercise the framing and dispatch boundary without gameplay side effects.
# Payload semantics are checked separately by each command's owner.
static func check(path:String,driver,frames) -> int:
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var id := int(row.command)
		var raw:PackedByteArray = frames.frame(id,row.text)
		driver.active = count%2==0
		driver.timing.half_trip = -1
		driver.timing.sent(id,Time.get_ticks_msec())
		var split := count%raw.size()
		assert(driver.ingest(raw.slice(0,split),id)==null)
		var result = driver.ingest(raw.slice(split),id)
		if row.stream!=null:
			assert(result is PackedByteArray and result.hex_encode()==row.stream)
		elif row.fields!=null:
			assert(result is PackedByteArray and result.get_string_from_utf8().split(":")==PackedStringArray(row.fields))
		elif id==50079:
			# The reference dispatcher omits the equipment dialog. Its UI
			# handler and the game server both implement the binary command.
			assert(result==row.text.to_utf8_buffer())
		else:
			assert(id in [1,20] and result==null)
		assert((driver.timing.half_trip>=0)==(row.ping==id),str([id,row.ping,driver.active]))
		count += 1
	driver.active = true
	var payload:PackedByteArray = driver.Proto.encode("g2_c_input_equip_and_materials",{1:"Gear",4:true,5:"T"})
	driver.ingest(frames.frame(50079,payload))
	assert(driver.windows.size()==1 and driver.windows[0].command==50079 and driver.windows[0].title=="Gear")
	driver.free()
	return count
