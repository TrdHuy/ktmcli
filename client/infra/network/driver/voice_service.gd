extends Node

const Proto = preload("res://infra/network/driver/proto.gd")
const MAX_SAMPLES := 44100*10
const CHANNELS := [2,3,4,5,6,7,8,9,10]
const INVALID := "ResponseData is not correct"
var push := ""
var pull := ""
var generation := 0

func configure(push_url:String,get_url:String):
	clear()
	push = push_url
	pull = get_url

func clear():
	# Invalidate responses when the role, connection or server changes.
	generation += 1

static func local_time() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%02d/%02d/%04d %02d:%02d:%02d"%[now.day,now.month,now.year,now.hour,now.minute,now.second]

static func valid_id(id:String) -> bool:
	return not id.is_empty() and id.length()<=128 and ("_"+id).is_valid_ascii_identifier()

static func failure(sending:bool,reason:String) -> Dictionary:
	var action := "Gửi tin nhắn thoại" if sending else "Tải nội dung tin nhắn thoại"
	return {"notice":"%s thất bại. Mã lỗi: '%s'."%[action,reason]}

func outgoing(role_id:int,zone_id:int,from_name:String,to_name:String,channel:int,audio:PackedByteArray,stamp:String) -> Dictionary:
	if role_id<=0 or from_name.is_empty() or channel not in CHANNELS or audio.is_empty() or audio.size()>MAX_SAMPLES:
		return {}
	# This opaque identifier is part of the chat protocol, not audio authentication.
	var id := ("%d|%d|%s"%[role_id,zone_id,stamp]).md5_text().to_upper()
	var payload := {1:id,2:from_name,3:to_name,4:channel,5:{1:audio}}
	return {"generation":generation,"id":id,"channel":channel,"to":to_name,
		"body":Proto.encode("chat_voice_data",payload)}

func incoming(id:String) -> Dictionary:
	if not valid_id(id):
		return {}
	return {"generation":generation,"body":Proto.encode("get_voice_file",{1:id})}

func upload(role_id:int,zone_id:int,from_name:String,to_name:String,channel:int,audio:PackedByteArray) -> Dictionary:
	var request := outgoing(role_id,zone_id,from_name,to_name,channel,audio,local_time())
	if request.is_empty():
		return failure(true,INVALID)
	var answer := await post(push,request.body)
	return resolve(request,answer)

func download(id:String) -> Dictionary:
	var request := incoming(id)
	if request.is_empty():
		return failure(false,INVALID)
	var answer := await post(pull,request.body)
	return resolve(request,answer)

func post(url:String,body:PackedByteArray) -> Dictionary:
	if not (url.begins_with("https://") or RegEx.create_from_string("^http://127[.]0[.]0[.]1(:[0-9]+)?/").search(url)!=null):
		return {"error":"Chưa cấu hình dịch vụ thoại"}
	var http := HTTPRequest.new()
	http.timeout = 10
	http.max_redirects = 0
	http.body_size_limit = MAX_SAMPLES+4096
	http.accept_gzip = false
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/octet-stream"])
	if http.request_raw(url,headers,HTTPClient.METHOD_POST,body)!=OK:
		http.queue_free()
		return {"error":"Request is null"}
	var answer:Array = await http.request_completed
	http.queue_free()
	if answer[0]!=HTTPRequest.RESULT_SUCCESS:
		return {"error":"Không thể kết nối dịch vụ thoại"}
	if answer[1]<200 or answer[1]>=300:
		return {"error":"HTTP %d"%answer[1]}
	return {"body":answer[3]}

func resolve(request:Dictionary,answer:Dictionary) -> Dictionary:
	if request.get("generation")!=generation:
		return {}
	var sending := request.has("id")
	if answer.has("error"):
		return failure(sending,answer.error)
	if not answer.get("body") is PackedByteArray or answer.body.is_empty():
		return failure(sending,"ResponseData is null")
	var body := Proto.unwrap(answer.body)
	if body.is_empty():
		return failure(sending,INVALID)
	var row = Proto.decode("voice_chat_response" if sending else "server_get_audio_chat_data",body)
	if row==null:
		return failure(sending,INVALID)
	if sending:
		if row[1]==0:
			return failure(true,"Server can not save data")
		return {"chat":{"op":"chat","to":request.to,"channel":request.channel,"content":"@VOICE_"+request.id},
			"notice":"Gửi tin nhắn thành công!"}
	if not row[1] is PackedByteArray or row[1].is_empty() or row[1].size()>MAX_SAMPLES:
		return failure(false,INVALID)
	return {"audio":row[1]}
