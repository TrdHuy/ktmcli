# Tin nhắn thoại của phiên đang chơi. Phiên đổi trong lúc chờ thì bỏ kết quả.
extends "contract/speech.gd"

var link
var voice

func _init(session,service):
	link = session
	voice = service

func open(active:bool) -> void:
	voice.configure_session(link.driver.settings if active and not link.spectating else {})

func ready() -> bool:
	return not link.spectating and link.phase=="playing"

func send(to:String,channel:int,audio:PackedByteArray) -> String:
	if not ready():
		return ""
	var driver = link.driver
	var owner := owned()
	var result:Dictionary = await voice.upload(owner[0],owner[1],driver.role_name,to,channel,audio)
	if link.phase!="playing" or result.is_empty() or owner!=owned():
		return ""
	if result.has("chat") and not driver.send_chat(result.chat):
		return "Không thể gửi tin nhắn thoại."
	return result.get("notice","")

func receive(id:String) -> Dictionary:
	if not ready():
		return {}
	var owner := owned()
	var result:Dictionary = await voice.download(id)
	return result if link.phase=="playing" and owner==owned() else {}

# Nhân vật và khu đang chơi.
func owned() -> Array:
	return [link.driver.role_id,link.driver.character.get(37,0)]
