extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
var data := {}
var needs_save := false
var role_load := 0

static func defaults() -> Dictionary:
	return {
		1:{1:true,2:50,3:50,4:true,5:true,6:20,7:true,8:true,9:false,10:false,
			11:[-1,-1,-1,-1,-1],12:-1,13:-1,14:true,15:true,16:true,17:false,18:true,19:false},
		2:{1:true,2:800,3:true,4:1,5:true,6:1,7:true,8:true,9:1,10:true},
		3:{1:true,2:800,3:1,4:[-1,-1,-1,-1,-1],5:true,6:false,7:false,8:true,9:true,10:false},
		4:{1:-1,2:-1}}

func load_role(text:String):
	role_load += 1
	data = {}
	# Match Convert.FromBase64String for wrapped role settings.
	text = text.replace(" ","").replace("\r","").replace("\n","").replace("\t","")
	if not text.is_empty() and text.length()%4==0:
		var bytes := Marshalls.base64_to_raw(text)
		if not bytes.is_empty():
			var decoded = Proto.decode("auto_setting_config",Proto.unwrap(bytes),[1,2,3,4])
			if decoded:
				data = decoded
	needs_save = data.is_empty()
	if needs_save:
		data = defaults()

func encode() -> String:
	return Marshalls.raw_to_base64(Proto.encode("auto_setting_config",data))

func accepts() -> bool:
	return not data.is_empty() and data[1][15]
