extends SceneTree

const Driver = preload("res://infra/network/driver/session.gd")
const Friends = preload("res://infra/network/driver/friends.gd")
const Proto = preload("res://infra/network/driver/proto.gd")

func frame(cmd:int,body:PackedByteArray) -> PackedByteArray:
	var head := PackedByteArray()
	head.resize(6)
	head.encode_u32(0,body.size()+2)
	head.encode_u16(4,cmd)
	return head+body

func listing(rows:Array) -> PackedByteArray:
	var body := PackedByteArray()
	for row in rows:
		var data := Proto.encode("friend_data",row)
		body.append(10)
		body.append_array(Proto.varint(data.size()))
		body.append_array(data)
	return body

func _initialize():
	verify.call_deferred()

class Sink extends Driver:
	var packets := []
	func send_text(command:int,body:String) -> bool:
		packets.append([command,body])
		return true

func verify():
	var host := preload("res://infra/network/session.gd").new()
	var sink := Sink.new()
	sink.role_id = 9
	host.driver.free()
	host.driver = sink
	await host.perform("friends",{"action":"list"})
	host.phase = "playing"
	await host.perform("friends",{"action":"list"})
	await host.perform("friends",{"action":"add","role":11,"name":"A:B","kind":2})
	await host.perform("friends",{"action":"ask","role":11})
	assert(sink.packets==[[142,"9"],[146,"11"]])
	sink.free()
	host.free()

	var d := Driver.new()
	var ref := Friends.new()
	d.active = true
	d.role_id = 9
	d.character = {1:9}
	var book = d.friends
	var count := 0
	for action in ["list","add","ask","reject","remove","unknown"]:
		for kind in [-1,0,1,2,3]:
			for nickname in ["An","A:B",""]:
				var intent := {"action":action,"role":11,"name":nickname,"kind":kind,"db":3}
				assert(book.request(intent,9)==Friends.request(intent,9))
				count += 1
	var group := listing([{1:8,2:20,3:"An"},{1:4,2:40,3:"C"},{1:8,2:21,3:"Bình"}])
	var invite := Proto.encode("role_data_mini",{2:18,3:"Minh",7:38,37:4294967300})
	var add := Proto.encode("friend_data",{1:7,2:18,3:"Minh",10:2})
	for packets in [
		[[142,group.compress(FileAccess.COMPRESSION_DEFLATE)],[146,invite],[146,invite]],
		[[146,Proto.encode("role_data_mini",{2:18,3:"Another"})]],
		[[143,add]],
		[[143,Proto.encode("friend_data",{1:7,2:18,3:"Minh",10:-1})]],
		[[143,Proto.encode("friend_data",{1:-10000})],[143,Proto.encode("friend_data",{1:-10001,10:9})]],
		[[143,Proto.encode("friend_data",{1:-2})],[143,PackedByteArray([255])]],
		[[144,"7:Minh:2".to_utf8_buffer()],[144,"bad".to_utf8_buffer()]],
		[[146,invite],[145,"10:Minh".to_utf8_buffer()]],
		[[145,"9:18".to_utf8_buffer()],[145,"9:x".to_utf8_buffer()]],
		[[142,PackedByteArray([255])],[146,PackedByteArray([16,1])]],
		[[142,PackedByteArray()]],
		[[143,Proto.encode("friend_data",{1:3,2:11})]]]:
		for packet in packets:
			var note := ref.receive(packet[0],packet[1],9)
			d.ingest(frame(packet[0],packet[1]))
			assert(d.drain_notices().is_empty())
			assert(d.tips==([] if note.is_empty() else [note]))
			d.tips.clear()
			assert(book.contacts==ref.contacts and book.requests==ref.requests)
			count += 1
		assert(book.snapshot()==ref.snapshot())
		assert(book.snapshot().is_empty() and ref.snapshot().is_empty())
	d.ingest(frame(142,group)+frame(146,invite)+frame(143,add))
	var view:Dictionary = book.snapshot()
	assert(view.open and view.contacts.size()==3 and view.requests.is_empty())
	assert(view.contacts[0][3]=="Bình" and view.contacts[1][1]==4)
	d.ingest(frame(146,invite))
	d.drop()
	assert(book.contacts.is_empty() and book.requests.is_empty() and book.snapshot().is_empty())
	assert(view.contacts.size()==3)
	d.free()
	preload("res://tests/contact_details.gd").run(root,preload("res://ui/friends.gd"),
		preload("res://infra/network/driver/core_contacts.gd"),Proto)
	print("PASS contact driver ",ProjectSettings.get_setting("ktmcore/contacts","script")," ",count)
	quit()
