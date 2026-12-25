extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
# Reserved in the protocol. NPC and item dialogs are separate server messages.
const CLIENT_SERVER_LUA := 50136

var catalog := {}
var current := {}
var changed := false

func reset():
	current = {}
	changed = false

func receive(command:int,body:PackedByteArray):
	if command==50033:
		reset()
		changed = true
		return
	if command not in [50005,50030]:
		return
	var item := command==50030
	var data = Proto.decode("g2_c_lua_item_dialog" if item else "g2_c_lua_npcdialog",Proto.unwrap(body))
	# Item dialogs carry an extra database id before the shared text and options.
	var start := 4 if item else 3
	if data==null or not data[start] is String:
		return
	var identity := {"id":data[1],"npc":data[2]}
	if item:
		if not catalog.has(str(data[2])):
			return
		identity = {"id":data[1],"npc":0,"item_id":data[2],"db_id":data[3]}
	var rewards:Array = data[start+2] if data[start+2]!=null else []
	current = {"identity":identity,"body":data[start],"title":catalog[str(data[2])].Name if item else "","choices":data[start+1] if data[start+1]!=null else {},
		"rewards":rewards,"selectable":data[start+3] and not rewards.is_empty(),"params":data[start+4]}
	changed = true

func take(residents:Dictionary) -> Dictionary:
	if not changed:
		return {}
	changed = false
	if current.is_empty():
		return {"close":true}
	var result:Dictionary = current.identity.duplicate()
	var npc = residents.get(result.npc)
	result.title = current.title
	if result.npc>0 and npc!=null and npc[3] is String:
		result.title = npc[3]
	result.body = current.body
	result.selectable = current.selectable
	result.choices = {} if current.selectable else current.choices.duplicate()
	result.items = []
	for row in current.rewards:
		result.items.append({"id":row[1],"quantity":row[2],"bound":row[3]})
	return result

func reply(data:Dictionary) -> Dictionary:
	if current.is_empty():
		return {}
	var identity:Dictionary = current.identity
	if identity.has("item_id")!=data.has("item_id"):
		return {}
	for key in identity:
		if identity[key]!=data.get(key):
			return {}
	var selected = null
	var answer := 0
	if current.selectable:
		var index:int = data.get("item",-1)
		if index<0 or index>=current.rewards.size():
			return {}
		selected = current.rewards[index]
	elif current.choices.has(data.get("choice")):
		answer = data.choice
	else:
		return {}
	if identity.has("item_id"):
		return {"command":50031,"body":Proto.encode("c2_g_lua_item_dialog",
			{1:identity.id,2:identity.item_id,3:identity.db_id,4:answer,5:selected,6:current.params})}
	return {"command":50006,"body":Proto.encode("c2_g_lua_npcdialog",
		{1:identity.id,2:identity.npc,3:answer,4:selected,5:current.params})}
