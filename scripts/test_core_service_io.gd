extends SceneTree
const Http = preload("res://src/infra/network/driver/http_task.gd")
const HttpOld = preload("../out/baseline/infra/network/driver/http_task.gd")
const Channel = preload("res://src/infra/network/channel.gd")
const ChannelOld = preload("../out/baseline/infra/network/channel.gd")
const Queue = preload("res://src/infra/network/driver/request_queue.gd")

func _initialize():
	for path in ["VerifyAccount.aspx","LoginSDK.aspx","GetServerList.aspx","RegisterSDK.aspx","ChangePasswordSDK.aspx","unknown"]:
		for kind in [Http.RAW,Http.FORM,"other"]:
			assert(Http.sdk_seconds(path,kind)==HttpOld.script_sdk_seconds(path,kind))
	for result in [HTTPRequest.RESULT_SUCCESS,HTTPRequest.RESULT_TIMEOUT,HTTPRequest.RESULT_CANT_CONNECT]:
		for status in [199,200,299,300,404]:
			var body := PackedByteArray([23,45])
			assert(Http.response(result,status,body)==HttpOld.script_response(result,status,body))
	var payload := {"op":"chào","n":1.0}
	var bytes := Channel.wrap(payload)
	assert(bytes==ChannelOld.script_wrap(payload))
	for split in bytes.size()+1:
		var channel := Channel.new()
		var rows := channel.consume(bytes.slice(0,split))
		rows.append_array(channel.consume(bytes.slice(split)+bytes))
		assert(rows==[payload,payload])
		assert(channel.consume("020000005b5d".hex_decode()).is_empty() and channel.rejected)
		assert(channel.consume(bytes).is_empty())
	assert(Channel.wrap({"op":"z".repeat(Channel.LIMIT)}).is_empty())
	var queue := Queue.new()
	queue.enqueue("a",Queue.Mode.GET_PROGRESS,1,11,3)
	queue.enqueue("a",Queue.Mode.GET,2,12,9)
	var jobs := queue.dispatch(10)
	assert(jobs.size()==1)
	var id:int = jobs[0].id
	assert(queue.update(13,{id:{"progress":0.25}})==[{"id":1,"progress":0.25}])
	assert(queue.update(13.1,{}).size()==2)
	assert(queue.update(14,{}).is_empty())
	print("PASS service_io ","native")
	quit()
