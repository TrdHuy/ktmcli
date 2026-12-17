extends RefCounted

const Dialog = preload("res://app/client_dialog.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
enum Page { NONE, LOCAL, SUBMIT, EMAIL, REPLACE, DONE, REGISTRATION, RECOVER }
const MODES := ["","register","recover","email","replace"]
const ERRORS := ["","Tên đăng nhập không hợp lệ!","Mật khẩu phải tối thiểu 8 ký tự có chữ hoa và chữ thường",
	"Mật khẩu nhập vào không khớp!","Email không hợp lệ!","Số điện thoại không hợp lệ!",
	"Bạn đã nhập sai mã, vui lòng nhập lại!","Hãy nhập mã xác thực."]
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
const PUNCTUATION := "!@#$%^&*(),.?\\[]{}|<>"
var intent := ""
var expected := ""
var pending := {}
var sending := false
var bridge := Core.create("session",&"KtmRecovery")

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
	var result := challenge()
	expected = ""
	for i in 6:
		if i in result.marked:
			expected += result.text[i]
	if bridge:
		bridge.renew(result.text,PackedInt32Array(result.marked))
	return result

static func challenge() -> Dictionary:
	var slots := [0,1,2,3,4,5]
	slots.shuffle()
	var marked := slots.slice(0,3)
	var text := ""
	for i in 6:
		text += ALPHABET[randi_range(0,ALPHABET.length()-1)]
	return {"page":"local","text":text,"marked":marked,"seconds":30}

func clear():
	if bridge:
		bridge.clear()
	intent = ""
	expected = ""
	pending = {}
	sending = false

func step(action:String,fields:Dictionary) -> Dictionary:
	if not bridge:
		return script_step(action,fields)
	if Core.mode("session")=="native":
		var result := core_step(action,fields)
		if result.has("submit"):
			if action in ["register","recover","replace"]:
				pending = fields.duplicate()
				pending.erase("repeat_password")
			elif action=="email":
				pending.answer = fields.answer
			result.fields = pending.duplicate()
		elif result.get("page")=="local" and action in ["register","recover"]:
			pending = fields.duplicate()
			pending.erase("repeat_password")
		return result
	var decided := core_step(action,fields)
	# script_step renews through renew(), which hands the shown letters to the core as well.
	var original := script_step(action,fields)
	Core.check("session","access "+action,summary(decided),summary(original))
	return original

static func summary(result:Dictionary) -> String:
	if result.has("error"):
		return "error "+result.error
	if result.has("submit"):
		return "submit "+result.submit
	return result.get("page","")

func core_step(action:String,fields:Dictionary) -> Dictionary:
	var result := [Page.NONE,0]
	match action:
		"register","recover","replace":
			result = bridge.begin(MODES.find(action),fields)
			if result[1]:
				var error:String = ERRORS[result[1]]
				return {"error":error,"dialog":Dialog.message(error,"Lỗi đăng ký",{})}
		"refresh":
			if MODES[bridge.mode()] in ["register","recover"]:
				result[0] = Page.LOCAL
		"local":
			result = bridge.local(str(fields.get("answer","")))
		"email":
			var answer := str(fields.get("answer",""))
			result = bridge.confirm(answer,answer.md5_text())
	if result[1]:
		return {"error":ERRORS[result[1]]}
	if result[0]==Page.SUBMIT:
		return {"submit":MODES[bridge.mode()]}
	if result[0]==Page.LOCAL:
		var shown := challenge()
		return shown if bridge.renew(shown.text,PackedInt32Array(shown.marked)) else {}
	return {}

func script_step(action:String,fields:Dictionary) -> Dictionary:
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
	if not bridge:
		return script_complete(result)
	var previous:String = MODES[bridge.mode()]
	var code = null if result.is_empty() else result.get("code")
	var page:int = bridge.complete(code,str(result.captcha) if result.get("captcha") else "")[0]
	var decided := {}
	match page:
		Page.REGISTRATION, Page.RECOVER:
			decided = rejected(previous,result)
		Page.EMAIL:
			decided = {"page":"email","seconds":result.expiry,"address":pending.get("email","")}
		Page.REPLACE:
			decided = {"page":"replace"}
		Page.DONE:
			decided = finished(previous)
	if Core.mode("session")=="native":
		sending = false
		intent = MODES[bridge.mode()]
		if page!=Page.EMAIL:
			pending = {}
		return decided
	var original := script_complete(result)
	Core.check("session","access complete",decided,original)
	return original

static func rejected(previous:String,result:Dictionary) -> Dictionary:
	var message:String = result.get("message","") if result.get("message") else ""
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

static func finished(previous:String) -> Dictionary:
	var message := "Đăng ký thành công!" if previous=="register" else "Cập nhật mật khẩu thành công!"
	return {"page":"done","message":message,"back":"register" if previous=="register" else "recover",
		"dialog":Dialog.message(message,"Đăng ký" if previous=="register" else "Thông báo!",{})}

func script_complete(result:Dictionary) -> Dictionary:
	sending = false
	var previous := intent
	var ok:bool = not result.is_empty() and result.code==(0 if previous=="register" else 200)
	if not ok:
		clear()
		return rejected(previous,result)
	if previous=="recover":
		intent = "email"
		expected = result.captcha if result.captcha else ""
		return {"page":"email","seconds":result.expiry,"address":pending.email}
	if previous=="email":
		clear()
		return {"page":"replace"}
	clear()
	return finished(previous)
