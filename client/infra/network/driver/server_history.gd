extends RefCounted

const Core = preload("res://infra/network/driver/core_roles.gd")

const Proto = preload("res://infra/network/driver/proto.gd")
const FALLBACK := "LastServerInfoID"
var preferences := ConfigFile.new()
var path := "user://server-history.cfg"
var loaded := false

func load_once():
	if loaded:
		return
	if FileAccess.file_exists(path):
		preferences.load(path)
	loaded = true

func select(id:int):
	load_once()
	preferences.set_value("last","id",id)
	preferences.save(path)

static func order(previous:String,server:int) -> String:
	# Unity splits an empty string into one empty entry, including on first use.
	var ids := previous.split(",")
	var index := ids.find(str(server))
	if index>=0:
		ids.remove_at(index)
	ids.insert(0,str(server))
	return ",".join(ids.slice(0,5))

static func packet(stamp:int,server:int,user:String) -> PackedByteArray:
	return Proto.encode("client_server_list_data_ex",{1:stamp,2:str(stamp).md5_text().to_upper(),3:server,4:user})

func visit(uid:String,server:int,stamp:int) -> PackedByteArray:
	load_once()
	var user := uid.replace(":","")
	if user in ["","-1"]:
		user = FALLBACK
	var key := user.sha256_text()
	var previous:String = preferences.get_value("users",key,"")
	if previous.is_empty():
		var legacy = preferences.get_value("last","history",0)
		if legacy is int and legacy>0:
			previous = str(legacy)
	var decision := choose(user,server,previous,bool(preferences.get_value("last","sent",false)))
	var recent:String = decision[0]
	var send:bool = decision[1]
	preferences.set_value("users",key,recent)
	preferences.set_value("users",FALLBACK.sha256_text(),recent)
	preferences.set_value("last","history",recent)
	preferences.set_value("last","sent",true)
	select(server)
	return packet(stamp,server,user) if send else PackedByteArray()

static func choose(user:String,server:int,previous:String,sent:bool) -> Array:
	var native := Core.shared()
	if native and Core.mode=="native":
		return native.history(user,server,previous,sent)
	var send := previous.is_empty() or not sent or previous.get_slice(",",0)!=str(server)
	var original := [order(previous,server),send]
	if native:
		Core.check("history",native.history(user,server,previous,sent),original)
	return original
