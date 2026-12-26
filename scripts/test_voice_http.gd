extends SceneTree

const Services = preload("res://src/infra/services.gd")
const Chat = preload("res://src/ui/chat.gd")
const Codec = preload("res://src/infra/network/proto.gd")
const PUSH := "http://127.0.0.1:4321/upload"
const PULL := "http://127.0.0.1:4321/download"

class Capture extends "res://src/infra/network/driver.gd":
	var frames := []
	func write_frame(packet:PackedByteArray) -> Error:
		frames.append(packet)
		return OK

class FakeRequest extends Node:
	signal request_completed(result:int,status:int,headers:PackedStringArray,body:PackedByteArray)
	var max_redirects := -1
	var timeout := -1
	var body_size_limit := -1
	var accept_gzip := true
	var data := {}

	func request_raw(url:String,headers:PackedStringArray,method:int,body:PackedByteArray) -> Error:
		assert(method==HTTPClient.METHOD_POST and headers==PackedStringArray(["Content-Type: application/octet-stream"]))
		assert(max_redirects==0 and not accept_gzip and timeout==10 and body_size_limit==445096)
		assert(url==PUSH or url==PULL)
		data.count += 1
		if url==PUSH:
			var row = Codec.decode("chat_voice_data",body)
			assert(row[2]=="A" and row[3]=="B" and row[4]==7 and row[5][1]==data.samples)
			assert(row[1].length()==32)
			data.id = row[1]
		else:
			assert(Codec.decode("get_voice_file",body)[1]==data.id)
		finish.call_deferred()
		return OK

	func finish():
		request_completed.emit(data.result,200,PackedStringArray(),data.response)

class Offline extends "res://src/infra/network/voice_service.gd":
	var data := {"count":0,"result":HTTPRequest.RESULT_SUCCESS,"response":PackedByteArray([8,1])}
	func new_voice_request() -> Node:
		var http := FakeRequest.new()
		http.data = data
		return http

var responses := []

func exchange(services,action):
	responses.append(await services.exchange_voice(action))

func _initialize():
	verify.call_deferred()

func verify():
	var services := Services.new()
	var driver := Capture.new()
	services.gateway.link.driver.free()
	services.gateway.link.driver = driver
	services.gateway.voice.free()
	var voice := Offline.new()
	services.gateway.voice = voice
	services.gateway.talk.voice = voice
	services.gateway.add_child(voice)
	root.add_child(services)
	services.voice_session(false)
	driver.settings = {"sdk_port":4321,"sdk":"http://127.0.0.1:4321/"}
	driver.role_id = 7
	driver.role_name = "A"
	driver.character = {37:2}
	var chat := Chat.new()
	root.add_child(chat)
	chat.target.text = "B"
	chat.select_channel(7)
	var recorder = services.recorder.device
	assert(recorder.record(true) and recorder.input==null)
	recorder.feed(PackedFloat32Array([-1,-0.5,0,0.5,1]))
	chat.voice.completed(recorder.stop_recording())
	voice.data.samples = recorder.result_data.duplicate()
	chat.voice.send.pressed.emit()
	var actions := chat.take_voice()
	assert(actions.size()==2 and actions[1].op=="voice_release")
	var send:Dictionary = actions[0]
	assert((await services.exchange_voice(send)).is_empty() and voice.data.count==0)
	services.gateway.link.phase = "playing"
	services.voice_session(true)
	recorder.result_data = voice.data.samples.duplicate()
	assert((await services.exchange_voice(send)).contains("Chưa cấu hình") and voice.data.count==0)
	voice.configure_session({"push_voice_url":"http://example.invalid/","get_voice_url":false})
	assert((await services.exchange_voice(send)).contains("Chưa cấu hình") and voice.data.count==0)
	assert(voice.pull.is_empty())
	driver.settings = {"push_voice_url":PUSH,"get_voice_url":PULL}
	services.voice_session(true)
	recorder.result_data = voice.data.samples.duplicate()
	for status in [0,-1,2]:
		voice.data.response = PackedByteArray([8])+Codec.varint(status)
		var message:String = await services.exchange_voice(send)
		assert(message.contains("Server can not save data") and driver.frames.is_empty())
	voice.data.result = HTTPRequest.RESULT_TIMEOUT
	assert((await services.exchange_voice(send)).contains("Request is null") and driver.frames.is_empty())
	voice.data.result = HTTPRequest.RESULT_SUCCESS
	voice.data.response = PackedByteArray([8,1])
	exchange(services,send)
	recorder.release()
	await process_frame
	assert(responses.pop_front()=="Gửi tin nhắn thành công!" and driver.frames.size()==1)
	var frame:PackedByteArray = driver.frames.pop_front()
	preload("res://tests/social_wire.gd").mask_range(frame,0,frame.size(),driver.Wire.MASK)
	assert(frame.decode_u16(4)==159)
	var row = Codec.decode("sprite_chat",frame.slice(11))
	assert(row[1]=="A" and row[2]=="B" and row[3]=="@VOICE_"+voice.data.id and row[4]==7)
	var tag:String = "VoiceChat_"+voice.data.id
	var targets := chat.bindings('<link="'+tag+'">[Tin nhắn thoại]</link>',[])
	chat.clicked(targets[tag])
	var download:Dictionary = chat.events.pop_back()
	voice.data.response = Codec.encode("server_get_audio_chat_data",{1:voice.data.samples})
	assert((await services.exchange_voice(download)).is_empty())
	assert(recorder.player.stream.data.size()==10 and recorder.player.stream.mix_rate==44100)
	var held := []
	preload("res://tests/voice_chat.gd").track(recorder.player,held)
	recorder.release()
	exchange(services,download)
	driver.role_id += 1
	await process_frame
	assert(responses.pop_front()=="" and recorder.player.stream==null)
	voice.data.response = PackedByteArray([8,1])
	recorder.result_data = voice.data.samples.duplicate()
	exchange(services,send)
	services.voice_session(false)
	assert(voice.push.is_empty() and voice.pull.is_empty())
	services.voice_session(true)
	await process_frame
	assert(responses.pop_front()=="" and driver.frames.is_empty() and voice.data.count==8)
	var end := Time.get_ticks_msec()+3000
	while held.any(func(ref): return ref.get_ref()!=null) and Time.get_ticks_msec()<end:
		await process_frame
	assert(held.all(func(ref): return ref.get_ref()==null))
	chat.free()
	services.free()
	print("PASS voice http upload, channel, SDK rejection, playback and stale replies")
	quit()
