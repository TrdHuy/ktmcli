# Cửa của phiên: session.gd giữ các bước đăng nhập và vào map, driver.gd giữ giao thức.
extends "contract/gateway.gd"

const Endpoint = preload("endpoint.gd")
const Proto = preload("proto.gd")
var link := preload("session.gd").new()
var voice := preload("voice_service.gd").new()
var log := preload("trace.gd").new(link.driver.perf)
var talk := preload("speech.gd").new(link,voice)

func _init():
	add_child(voice)
	add_child(link)

func trace() -> Trace:
	return log

func speech() -> Speech:
	return talk

func address() -> String:
	return Endpoint.parse(Endpoint.origin()).get("base","")

func set_device(id:String) -> void:
	link.driver.device = id

func set_release(app_version:int,content_version:String) -> void:
	link.driver.release.configure(app_version,content_version)

func bind_names(titles:Dictionary,items:Dictionary) -> void:
	link.bind_titles(titles)
	link.bind_dialog_items(items)

func phase() -> String:
	return link.phase

func spectating() -> bool:
	return link.spectating

func snapshot() -> Dictionary:
	var data:Dictionary = link.snapshot()
	if data.phase=="authenticating":
		data.login_wait = link.driver.login_wait
	return data

func character() -> Dictionary:
	return link.driver.character

func perform(op:String,data:Dictionary) -> void:
	await link.perform(op,data)

func account_request(action:String,fields:Dictionary) -> Dictionary:
	return await link.account_request(action,fields)

func take_switch() -> bool:
	return link.take_switch()

func take_login() -> Array:
	return link.driver.take_login()

func take_version_warning() -> String:
	return link.driver.release.take_warning()

func pending_map() -> int:
	return link.pending_map()

func spawn() -> Vector2:
	return link.driver.spawn

func finish_region(loaded:bool,missing:=false,message:="",title:="") -> void:
	await link.finish_region(loaded,missing,message,title)

func abandon_region(message:String) -> void:
	link.driver.drop()
	link.driver.failure = message
	link.resources_failed()

func item_rolls(rows:Array) -> Dictionary:
	var result := {}
	var valid := RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$")
	for row in rows:
		var value = row.get(8)
		if not value is String or value.is_empty() or value.length()%4 or not row.has(1):
			continue
		if not valid.search(value):
			continue
		var raw := Marshalls.base64_to_raw(value)
		if raw.size():
			var rolls = Proto.decode("item_gen_byte_data",raw)
			if rolls!=null:
				result[row[1]] = rolls
	return result
