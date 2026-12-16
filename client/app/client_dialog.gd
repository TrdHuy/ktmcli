extends RefCounted

# A null action hides the button. An empty action closes the dialog locally.
static func message(content:String,title:String="Thông báo",ok=null,cancel=null) -> Dictionary:
	return {"title":title,"content":content,"ok":ok,"cancel":cancel,"welcome":false}

static func update_resources() -> Dictionary:
	return message("Có tài nguyên cần tải, ấn OK để bắt đầu tải xuống.","Thông báo",
		{"op":"answer_update","accepted":true},{"op":"answer_update","accepted":false})

static func welcome(content:String="Nội dung bài văn tế...",title:String="Xin chào") -> Dictionary:
	var dialog := message(content,title,{})
	dialog.welcome = true
	return dialog

static func waiting(action:String) -> Dictionary:
	match action:
		"login","recover":
			return message("Đang kiểm tra thông tin tài khoản, xin đợi giây lát...")
		"directory":
			return message("Đang tải thông tin Server...")
		"server":
			return message("Đang kết nối tới Server...")
		"roster":
			return message("Đang tải danh sách nhân vật, xin chờ giây lát...")
		"register":
			return message("Đang đăng ký tài khoản, xin đợi giây lát...")
		"email":
			return message("Đang xác thực tài khoản, xin đợi giây lát...")
		"replace":
			return message("Đang cập nhật tài khoản, xin đợi giây lát...")
		"reconnect":
			return message("Đang kết nối lại với máy chủ...")
	return {}

static func session(phase:String,failure:String="",failure_title:String="") -> Dictionary:
	match phase:
		"creation":
			if failure:
				return message(failure,failure_title,{})
		"creating":
			return message("Đang khởi tạo nhân vật...")
		"entering":
			return message("Đang vào game...")
		"authenticating":
			return waiting("login")
		"reconnecting":
			return waiting("reconnect")
		"resource_error":
			return message(failure,failure_title if failure_title else "Lỗi tải tài nguyên",{"op":"exit_game"})
		"guest","servers":
			if not failure.is_empty():
				return message(failure,failure_title if failure_title else "Lỗi đăng nhập",{})
	return {}
