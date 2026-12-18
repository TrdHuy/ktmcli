extends RefCounted

const Core = preload("res://infra/network/driver/core_roles.gd")
var bridge := Core.create()

const Proto = preload("res://infra/network/driver/proto.gd")
const Endpoint = preload("res://infra/network/endpoint.gd")
const STATES := {4:"Tốt",3:"Bận",2:"Đầy",1:"Bảo trì"}
var groups := []
var by_id := {}
var last := -1
var failure := ""

func reset():
	failure = ""
	groups.clear()
	by_id.clear()
	last = -1

func summarize(records:Array) -> Array:
	var rows := []
	for record in records:
		var id:int = record[2]
		if not by_id.has(id):
			by_id[id] = record
		rows.append({"id":id,"name":record[5],"status":STATES.get(record[7],"Bảo trì"),
			"message":record[13] if record[13]!=null else ""})
	return rows

func load_list(payload:PackedByteArray) -> bool:
	reset()
	if payload.is_empty():
		failure = "Không thể tải danh sách máy chủ. Hãy thử thoát game và đăng nhập lại."
		return false
	var result = Proto.decode("buff_server_list_data_ex",Proto.unwrap(payload))
	if result==null or result[2].is_empty():
		failure = "Dịch vụ đang bảo trì, hãy thử đăng nhập lại sau."
		return false
	var rows := summarize(result[1])
	var recent:int = result[3].get(2,-1) if result[3] is Dictionary else -1
	var layout:Array = []
	if bridge:
		layout = bridge.load_servers(result[1],result[2],recent)
		if Core.mode=="native":
			last = layout[0]
			for group in layout[1]:
				var first:int = group[0]
				if first==0:
					groups.append({"title":"Máy chủ đề cử","rows":summarize(result[2])})
				else:
					var end:int = first-1+group[1]
					groups.append({"title":"Cụm %d - %d"%[first,end],"rows":rows.slice(first-1,end)})
			return true
	if by_id.has(recent):
		last = recent
	groups.append({"title":"Máy chủ đề cử","rows":summarize(result[2])})
	for i in range(ceili(rows.size()/10.0)-1,-1,-1):
		var first := i*10
		var end := mini(first+10,rows.size())
		groups.append({"title":"Cụm %d - %d"%[first+1,end],"rows":rows.slice(first,end)})
	if bridge:
		var order := [[0,result[2].size()]]
		for i in range(1,groups.size()):
			order.append([(groups.size()-i-1)*10+1,groups[i].rows.size()])
		Core.check("server list",layout,[last,order])
	return true

func select(id:int,forwards:Dictionary,direct:=false) -> Dictionary:
	if not by_id.has(id):
		return {}
	if bridge:
		var choice:Array = bridge.select_server(id,forwards.get(str(id)),direct)
		var result := {}
		match choice[0]:
			0: result = {"port":choice[1],"host":choice[2]}
			2: result = {"error":"Máy chủ được chọn hiện đang bảo trì."}
			3: result = {"error":"Chưa có kết nối QA đến máy chủ này."}
		if Core.mode=="native":
			return result
		var expected := script_select(id,forwards,direct)
		Core.check("server selection",result,expected)
		return expected
	return script_select(id,forwards,direct)

func script_select(id:int,forwards:Dictionary,direct:bool) -> Dictionary:
	if by_id[id][7]==1:
		return {"error":"Máy chủ được chọn hiện đang bảo trì."}
	# A forwarded port wins. The address in the list is used only when the
	# operator turned on direct_servers in session.json.
	var port = forwards.get(str(id))
	if typeof(port) not in [TYPE_INT,TYPE_FLOAT] or int(port)!=port or port<1 or port>65535:
		var host = by_id[id].get(8)
		if direct and host is String and Endpoint.valid_host(host) and Endpoint.valid_port(by_id[id].get(9)):
			return {"port":int(by_id[id][9]),"host":host}
		return {"error":"Chưa có kết nối QA đến máy chủ này."}
	return {"port":int(port),"host":""}
