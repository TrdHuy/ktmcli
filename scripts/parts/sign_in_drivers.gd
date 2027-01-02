# Các phiên giả dùng cho bài đăng nhập và chọn nhân vật.

class CreationSession:
	extends "res://src/infra/network/driver.gd"

	var requests := []
	var replies := {}

	func request(command:int,body:String) -> PackedByteArray:
		requests.append([command,body])
		return replies.get(command,PackedByteArray())

class SwitchSession:
	extends CreationSession
	var ports := []
	var redirect := false
	var pauses := []
	var cancel_transfer := false

	func wait_redirect(milliseconds:int):
		pauses.append(milliseconds)
		if cancel_transfer:
			drop()

	func connect_local(port:int) -> bool:
		ports.append(port)
		return true

	func request(command:int,body:String) -> PackedByteArray:
		if redirect and command==100:
			redirect = false
			requests.append([command,body])
			return "-11007:::".to_utf8_buffer()
		return super.request(command,body)

class LoginDirectory:
	extends "res://src/infra/network/driver.gd"
	var payload := PackedByteArray()

	func configure() -> bool:
		settings = {"login_marker":"","verify_marker":"","forwards":{}}
		return true

	func post(path:String,_kind:String,_body:PackedByteArray) -> Dictionary:
		if path=="LoginSDK.aspx":
			return {3:PackedByteArray([1])}
		assert(path=="VerifyAccount.aspx")
		return {1:"2".to_utf8_buffer(),2:"fixture".to_utf8_buffer(),3:10,4:"0".to_utf8_buffer(),5:PackedByteArray([2])}

	func fetch_sdk(path:String,_kind:String,body:PackedByteArray) -> PackedByteArray:
		assert(path=="GetServerList.aspx" and body.get_string_from_utf8()=="strUID=-1")
		return payload

class SignInTransport:
	extends LoginDirectory
	var checks := {}
	var response := {3:"mock".to_utf8_buffer()}
	var unavailable := ""
	var fetch_count := 0
	var requests := []
	var frame := ""
	var game_status := "3"
	var pauses := []

	func wait_redirect(milliseconds:int):
		pauses.append(milliseconds)
	var game_user := ""
	var game_flag := ""

	func configure() -> bool:
		settings = {"login_marker":"","verify_marker":"","forwards":{},"game_port":1111}
		return true

	func post(path:String,_kind:String,_body:PackedByteArray) -> Dictionary:
		sdk_unavailable = path==unavailable
		if sdk_unavailable:
			return {}
		return response if path=="LoginSDK.aspx" else checks

	func fetch_sdk(path:String,kind:String,body:PackedByteArray) -> PackedByteArray:
		fetch_count += 1
		return super.fetch_sdk(path,kind,body)

	func connect_local(_port:int) -> bool:
		return true

	func request(command:int,body:String) -> PackedByteArray:
		requests.append(command)
		match command:
			20:
				assert(body.get_slice(":",4)=="0")
				return frame.to_utf8_buffer()
			100:
				game_user = body.get_slice(":",1)
				game_flag = body.get_slice(":",5)
				return game_status.to_utf8_buffer()
			101:
				return "1:9$0$0$Guest$5$0$".to_utf8_buffer()
			104:
				return Proto.encode("role_data",{1:9,2:"Guest",12:6,13:11,14:14})
			105:
				return "9:0".to_utf8_buffer()
		return PackedByteArray()
