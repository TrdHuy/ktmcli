extends RefCounted

const Proto = preload("res://infra/network/driver/proto.gd")
const Core = preload("res://infra/network/driver/core_mode.gd")
const Updates = preload("res://infra/network/driver/updates.gd")

# This correction is authoritative in the current scene. It is neither
# a path endpoint nor a request to load another region.
# ktmcore/scene: relocation, life refresh and monster health are decided by
# ktmcore state/updates; the field writes are applied to the shared rows.
static func relocate(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	var core = Core.stateless("scene",&"KtmCharacter")
	if not core:
		return script_relocate(payload,role,character,peers,bots)
	var native := Core.mode("scene")=="native"
	var rows := [character,peers,bots] if native else [character.duplicate(true),peers.duplicate(true),bots.duplicate(true)]
	var result:Dictionary = core.relocate(payload.get_string_from_utf8(),rows[0],rows[1],rows[2])
	Updates.write(result.writes,rows[0],rows[1],rows[2])
	var event := {}
	if result.relocation!=null:
		event = {"relocate":Vector2(result.relocation[1],result.relocation[2]),"direction":result.relocation[3]}
		if result.relocation[0]!=role:
			event.peer = result.relocation[0]
	if native:
		return event
	var original := script_relocate(payload,role,character,peers,bots)
	Core.check("scene","relocate",[event,rows],[original,[character,peers,bots]])
	return original

static func script_relocate(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,bots:Dictionary) -> Dictionary:
	var fields := payload.get_string_from_utf8().split(":")
	if fields.size()!=4:
		return {}
	for value in fields:
		if not value.is_valid_int() or int(value)<-2147483648 or int(value)>2147483647:
			return {}
	var id := int(fields[0])
	var unit:Dictionary = character if id==role else peers.get(id,bots.get(id,{}))
	if not unit or id<=0 or int(fields[1])<0 or int(fields[2])<0:
		return {}
	for index in 3:
		unit[13+index] = int(fields[index+1])
	var event := {"relocate":Vector2(unit[13],unit[14]),"direction":unit[15]}
	if id!=role:
		event.peer = id
	return event

# 183 names the unit that died. Monsters go through monster_health.
static func fall(payload:PackedByteArray,character:Dictionary,peers:Dictionary,bots:Dictionary) -> int:
	var text := payload.get_string_from_utf8()
	var core = Core.stateless("scene",&"KtmCharacter")
	if not core:
		return script_fall(text,character,peers,bots)
	var native := Core.mode("scene")=="native"
	var rows := [character,peers,bots] if native else [character.duplicate(true),peers.duplicate(true),bots.duplicate(true)]
	var result:Dictionary = core.fall(text,rows[0],rows[1],rows[2])
	Updates.write(result.writes,rows[0],rows[1],rows[2])
	if native:
		return result.id
	var original := script_fall(text,character,peers,bots)
	Core.check("scene","fall",[result.id,rows],[original,[character,peers,bots]])
	return original

static func script_fall(text:String,character:Dictionary,peers:Dictionary,bots:Dictionary) -> int:
	text = text.strip_edges()
	if not text.is_valid_int() or int(text)<=0 or int(text)>2147483647:
		return 0
	var id := int(text)
	var unit:Dictionary = character if id==character.get(1) else peers.get(id,bots.get(id,{}))
	if unit:
		unit[16] = 0
	return id

# Legacy life refresh carries a position, but only updates resources.
# The separate revive message owns resurrection and placement.
static func refresh(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,monsters:Dictionary,live:Dictionary) -> Dictionary:
	var core = Core.stateless("scene",&"KtmCharacter")
	if not core:
		return script_refresh(payload,role,character,peers,monsters,live)
	var native := Core.mode("scene")=="native"
	var rows := [character,peers,monsters,live]
	if not native:
		rows = copies(character,peers,monsters,live)
	var event := {}
	var row = Proto.decode("sprite_relife_data",Proto.unwrap(payload),[1])
	if row!=null and row[1]>0:
		var id:int = row[1]
		var result:Dictionary = core.refresh(row,rows[0],rows[1],rows[2],is_same(rows[3].get(id),rows[2].get(id)))
		if result.detach:
			rows[3][id] = rows[3][id].duplicate()
		Updates.write(result.writes,rows[0],rows[1],{},rows[2])
		match result.refresh:
			2: event = {"peer":id,"hp":row[5],"refresh":true}
			3: event = {"monster":id}
	if native:
		return event
	var original := script_refresh(payload,role,character,peers,monsters,live)
	Core.check("scene","refresh",[event,rows],[original,[character,peers,monsters,live]])
	return original

# Deep copies that keep a visible monster sharing its network row.
static func copies(character:Dictionary,peers:Dictionary,monsters:Dictionary,live:Dictionary) -> Array:
	var rows := monsters.duplicate(true)
	var shown := {}
	for id in live:
		shown[id] = rows[id] if is_same(live[id],monsters.get(id)) else live[id].duplicate(true)
	return [character.duplicate(true),peers.duplicate(true),rows,shown]

static func script_refresh(payload:PackedByteArray,role:int,character:Dictionary,peers:Dictionary,monsters:Dictionary,live:Dictionary) -> Dictionary:
	var row = Proto.decode("sprite_relife_data",Proto.unwrap(payload),[1])
	if row==null or row[1]<=0:
		return {}
	if row[1]==role and character:
		for i in 3:
			character[16+2*i] = row[5+i]
	elif peers.has(row[1]):
		peers[row[1]][16] = row[5]
		return {"peer":row[1],"hp":row[5],"refresh":true}
	elif monsters.has(row[1]) and script_monster_health(monsters,live,row[1],row[5]):
		return {"monster":row[1]}
	return {}

static func monster_health(monsters:Dictionary,live:Dictionary,id:int,hp:int,limit:int=-1) -> bool:
	var core = Core.stateless("scene",&"KtmCharacter")
	if not core:
		return script_monster_health(monsters,live,id,hp,limit)
	var native := Core.mode("scene")=="native"
	var rows := [monsters,live] if native else copies({},{},monsters,live).slice(2)
	var result:Dictionary = core.health(rows[0],id,hp,limit,is_same(rows[1].get(id),rows[0].get(id)))
	if result.detach:
		rows[1][id] = rows[1][id].duplicate()
	Updates.write(result.writes,{},{},{},rows[0])
	if native:
		return result.changed
	var original := script_monster_health(monsters,live,id,hp,limit)
	Core.check("scene","monster health",[result.changed,rows],[original,[monsters,live]])
	return original

static func script_monster_health(monsters:Dictionary,live:Dictionary,id:int,hp:int,limit:int=-1) -> bool:
	var row:Dictionary = monsters[id]
	if row[9]==hp and (limit<0 or row[10]==limit):
		return false
	# Network records are shared with queued and visible actors. Preserve
	# a fallen actor until a revive packet supplies its new placement.
	var shown:Dictionary = live.get(id,{})
	if shown and shown[9]<=0 and hp>0 and is_same(shown,row):
		live[id] = shown.duplicate()
	row[9] = hp
	if limit>=0:
		row[10] = limit
	return is_same(live.get(id),row)
