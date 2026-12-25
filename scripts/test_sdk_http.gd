extends SceneTree

const Http = preload("res://src/infra/network/driver/http_task.gd")
const Voice = preload("res://src/infra/network/driver/voice_service.gd")
const Driver = preload("res://src/infra/network/driver/session.gd")

class FakeRequest extends Node:
	signal request_completed(result:int,status:int,headers:PackedStringArray,data:PackedByteArray)
	var timeout := -1
	var max_redirects := -1
	var use_threads := false
	var body_size_limit := -1
	var expected := {}
	var submitted := false

	func request_raw(url:String,headers:PackedStringArray,method:int,body:PackedByteArray) -> Error:
		assert(not submitted and use_threads and body_size_limit==1048576 and max_redirects==0)
		submitted = true
		assert(url=="http://127.0.0.1:4321/"+expected.path and method==HTTPClient.METHOD_POST)
		var binary:bool = expected.path=="VerifyAccount.aspx"
		assert(headers==PackedStringArray(["Content-Type: "+(Http.RAW if binary else Http.FORM)]))
		assert(timeout=={"VerifyAccount.aspx":10,"LoginSDK.aspx":0,"GetServerList.aspx":12}[expected.path])
		assert(not body.is_empty())
		if binary and expected.has("stamp"):
			var sent = Driver.Proto.decode("client_verify_siddata",body,[1,2,3])
			assert(sent[2]==expected.stamp)
			assert(sent[3]==("mock"+str(expected.stamp)).md5_text())
		if expected.get("reject",false):
			return FAILED
		finish.call_deferred()
		return OK

	func finish():
		request_completed.emit(expected.get("result",HTTPRequest.RESULT_SUCCESS),expected.get("status",200),
			PackedStringArray(),expected.get("body",PackedByteArray()))

class ReadRequest extends Node:
	signal request_completed(result:int,status:int,headers:PackedStringArray,data:PackedByteArray)
	var timeout := -1.0
	var max_redirects := -1
	var captured := ""
	var code := 200

	func request(url:String) -> Error:
		captured = url
		if code<0:
			return FAILED
		request_completed.emit.call_deferred(HTTPRequest.RESULT_SUCCESS,code,PackedStringArray(),PackedByteArray([7]))
		return OK

func check_reads():
	for code in [200,204,301,-1]:
		var request := ReadRequest.new()
		root.add_child(request)
		request.code = code
		var query = {"page":"2","name":"a+b"} if code==200 else null
		var answer:Dictionary = await Http.read(request,"http://127.0.0.1:4321/list",query,0.75)
		var suffix := "?page=2&name=a+b" if code==200 else ""
		assert(request.captured=="http://127.0.0.1:4321/list"+suffix)
		assert(request.timeout==0.75 and request.max_redirects==0 and request.is_queued_for_deletion())
		if code==200:
			assert(answer.body==PackedByteArray([7]) and answer.status==200)
		elif code==204:
			assert(answer.status==204)
		else:
			assert(not answer.has("body"))
			assert(answer.outcome==(Http.Outcome.REJECTED if code<0 else Http.Outcome.HTTP_ERROR))

class Offline extends Driver:
	var pending := []
	var stages := []
	var created := []

	# Simulate a one-hour wall-clock correction after the driver started.
	func local_ms() -> int:
		return 63890000000123+3600000

	func protocol_ms() -> int:
		return 63890000000123

	func configure() -> bool:
		settings = {"sdk_port":4321,"sdk":"http://127.0.0.1:4321/","login_marker":"mock","verify_marker":"mock","forwards":{}}
		return true

	func new_sdk_request() -> Node:
		assert(not pending.is_empty())
		var request := FakeRequest.new()
		request.expected = pending.pop_front()
		stages.append(login_wait)
		created.append(weakref(request))
		return request

func _initialize():
	verify.call_deferred()

func verify():
	var real := Driver.new()
	var origin:int = real.protocol_origin_ms
	var before:int = real.protocol_ms()
	real.drop()
	assert(real.protocol_origin_ms==origin and real.protocol_ms()>=before)
	assert(real.protocol_ms()-origin<=Time.get_ticks_msec())
	real.free()
	await check_reads()
	var driver := Offline.new()
	root.add_child(driver)
	await driver.configure()
	for path in ["LoginSDK.aspx?","VerifyAccount.aspx","../GetServerList.aspx"]:
		assert((await driver.fetch_sdk(path,Http.FORM,PackedByteArray([1]))).is_empty())
	driver.settings.sdk = ""
	assert((await driver.fetch_sdk("LoginSDK.aspx",Http.FORM,PackedByteArray([1]))).is_empty())
	assert(driver.created.is_empty())
	var token := PackedByteArray()
	Driver.Proto.append_value(token,3,"text","mock")
	var login := {"path":"LoginSDK.aspx","body":token}
	var verify_path := "VerifyAccount.aspx"
	var cases := [
		[{"reject":true},Http.Outcome.REJECTED],
		[{"result":HTTPRequest.RESULT_TIMEOUT},Http.Outcome.TIMEOUT],
		[{"result":HTTPRequest.RESULT_CANT_CONNECT},Http.Outcome.TRANSPORT],
		[{"status":503},Http.Outcome.HTTP_ERROR],
		[{"status":302},Http.Outcome.HTTP_ERROR],
	]
	for path in ["LoginSDK.aspx",verify_path]:
		for test in cases:
			if path==verify_path:
				driver.pending.append(login)
			driver.pending.append({"path":path,"body":token}.merged(test[0]))
			assert(not await driver.login("sample","mock"))
			assert(driver.sdk_result==test[1] and driver.sdk_unavailable)
			assert(driver.pending.is_empty() and driver.failure_title=="Lỗi kết nối")
			assert(driver.verified_account.is_empty() and driver.failure==Driver.SignIn.CONNECT)
		driver.pending = [login,{"path":path}] if path==verify_path else [{"path":path}]
		assert(not await driver.login("sample","mock"))
		assert(not driver.sdk_unavailable and driver.sdk_result==Http.Outcome.SUCCESS)
		assert(driver.failure==(Driver.SignIn.MAINTENANCE if path==verify_path else Driver.SignIn.FAILED))
	var identity := PackedByteArray()
	for pair in [[1,"7"],[2,"sdk"],[4,"0"],[5,"mock"]]:
		Driver.Proto.append_value(identity,pair[0],"text",pair[1])
	Driver.Proto.append_value(identity,3,"int",1)
	var list := Driver.Proto.encode("buff_server_list_data_ex",{2:[{2:7,5:"A",7:4}]})
	for offset in [0,4000000,-25000]:
		driver.timing.local_minus_server = offset
		@warning_ignore("integer_division")
		var stamp:int = (8077184001230000-offset)/10000
		driver.stages.clear()
		driver.pending = [login,{"path":verify_path,"body":identity,"stamp":stamp},{"path":"GetServerList.aspx","body":list}]
		assert(await driver.login("sample","mock") and driver.pending.is_empty())
		assert(driver.stages==["login","login","directory"])
	assert(driver.verified_account.uid=="7" and driver.failure.is_empty())
	await process_frame
	for ref in driver.created:
		assert(ref.get_ref()==null)
	driver.free()
	assert(Voice.voice_response(Http.response(HTTPRequest.RESULT_TIMEOUT,0,token)).error=="Request is null")
	assert(Voice.voice_response(Http.response(HTTPRequest.RESULT_SUCCESS,404,token)).error=="HTTP 404")
	assert(Voice.voice_response(Http.response(HTTPRequest.RESULT_SUCCESS,200,token)).body==token)
	print("PASS sdk http validation, deadline, error dispatch, recovery and cleanup")
	quit()
