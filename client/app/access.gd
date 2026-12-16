extends RefCounted

const Dialog = preload("res://app/client_dialog.gd")
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const PUNCTUATION := "!@#$%^&*(),.?\\[]{}|<>"
var intent := ""
var expected := ""
var pending := {}
var sending := false

static func email(text:String) -> bool:
	return RegEx.create_from_string(r"(*UCP)^[^@\s]+@[^@\s]+\.[^@\s]+$").search(text)!=null

static func phone(text:String) -> bool:
	return not text.strip_edges().is_empty() and RegEx.create_from_string(r"(*UCP)^(\+?\d{1,3}[-.\s]?)?(\(?\d{1,4}\)?[-.\s]?)?[\d\s.-]{7,15}$").search(text)!=null

static func valid_secret(text:String) -> bool:
	if text.to_utf16_buffer().size()<16 or not RegEx.create_from_string("[A-Z]").search(text):
		return false
	for ch in text:
		if ch in PUNCTUATION:
			return true
	return false

static func issue(mode:String,fields:Dictionary) -> String:
	if mode!="register" and fields.user.to_utf16_buffer().size()<16:
		return "Tên đăng nhập không hợp lệ!"
	if mode=="replace" and not valid_secret(fields.password):
		return "Mật khẩu phải tối thiểu 8 ký tự có chữ hoa và chữ thường"
	if mode!="recover" and fields.password!=fields.repeat_password:
		return "Mật khẩu nhập vào không khớp!"
	if not email(fields.email):
		return "Email không hợp lệ!"
	if mode=="register" and not phone(fields.phone):
		return "Số điện thoại không hợp lệ!"
	return ""

func renew() -> Dictionary:
	var slots := [0,1,2,3,4,5]
	slots.shuffle()
	var marked := slots.slice(0,3)
	var text := ""
	expected = ""
	for i in 6:
		var ch := ALPHABET[randi_range(0,ALPHABET.length()-1)]
		text += ch
		if i in marked:
			expected += ch
	return {"page":"local","text":text,"marked":marked,"seconds":30}

func clear():
	intent = ""
	expected = ""
	pending = {}
	sending = false

func step(action:String,fields:Dictionary) -> Dictionary:
	if sending:
		return {}
	if action in ["register","recover","replace"]:
		var error := issue(action,fields)
		if not error.is_empty():
			return {"error":error,"dialog":Dialog.message(error,"Lỗi đăng ký",{})}
		pending = fields.duplicate()
		pending.erase("repeat_password")
		intent = action
		if action!="replace":
			return renew()
	elif action=="refresh" and intent in ["register","recover"]:
		return renew()
	elif action=="local" and intent in ["register","recover"]:
		if fields.answer!=expected:
			return {"error":"Bạn đã nhập sai mã, vui lòng nhập lại!"}
	elif action=="email" and intent=="email":
		if fields.answer.strip_edges().is_empty():
			return {"error":"Hãy nhập mã xác thực."}
		if not expected.is_empty() and fields.answer.md5_text()!=expected:
			return {"error":"Bạn đã nhập sai mã, vui lòng nhập lại!"}
		pending.answer = fields.answer
	else:
		return {}
	sending = true
	return {"submit":intent,"fields":pending.duplicate()}

func complete(result:Dictionary) -> Dictionary:
	sending = false
	var previous := intent
	var ok:bool = not result.is_empty() and result.code==(0 if previous=="register" else 200)
	var message:String = result.get("message","") if result.get("message") else ""
	if not ok:
		clear()
		var title := "Lỗi!"
		if previous=="register":
			title = "Lỗi đăng ký"
			if result.get("network",false):
				message = "Đăng ký thất bại, vui lòng kiểm tra lại mạng."
			elif not message:
				message = "Đăng ký thất bại, vui lòng thử lại sau."
		elif not message:
			title = "Lỗi kết nối"
			message = "Không cập nhật. Hãy kiểm tra kết nối mạng."
		elif previous=="email":
			title = "Thông báo"
		return {"page":"register" if previous=="register" else "recover",
			"error":message,"dialog":Dialog.message(message,title,{})}
	if previous=="recover":
		intent = "email"
		expected = result.captcha if result.captcha else ""
		return {"page":"email","seconds":result.expiry,"address":pending.email}
	if previous=="email":
		clear()
		return {"page":"replace"}
	clear()
	message = "Đăng ký thành công!" if previous=="register" else "Cập nhật mật khẩu thành công!"
	return {"page":"done","message":message,"back":"register" if previous=="register" else "recover",
		"dialog":Dialog.message(message,"Đăng ký" if previous=="register" else "Thông báo!",{})}
