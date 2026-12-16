extends RefCounted
const Proto = preload("res://infra/network/driver/proto.gd")

static func open(code:int,body:PackedByteArray) -> Dictionary:
	var gear := code==50079
	var row = Proto.decode("g2_c_input_equip_and_materials" if gear else "g2_c_input_items",body)
	if row==null:
		return {}
	return {"name":"submission","open":true,"command":code,"title":row[1],"message":row[2],
		"detail":row[3],"required":row[4] if gear else true,"tag":row[5] if gear else row[4]}

static func encode(order:Dictionary) -> PackedByteArray:
	if order.command==50079:
		return Proto.encode("c2_g_input_equip_and_materials",{1:order.gear,2:order.rows,3:order.tag})
	return Proto.encode("c2_g_input_items",{1:order.rows,2:order.tag})

# The server can dismiss only a subset of the windows it can open.
const CLOSABLE := ["UIEnhance","UICrystalStoneSynthesis","UISplitEquipCrystalStones","UISplitCrystalStone"]
const OPEN_ONLY := ["UISignetEnhance","UICreateGuild","UICreateFamily","UIFamilyList",
	"UIGiftCode","UIEquipLevelUp","UIEquipRefineToFS"]

static func window(body:PackedByteArray) -> Dictionary:
	var row = Proto.decode("g2_c_open_ui",body,[1])
	if not row or (row[1] not in CLOSABLE and row[1] not in OPEN_ONLY):
		return {}
	if row[1] in ["UISplitEquipCrystalStones","UISplitCrystalStone"] and (not row[2] is Array or row[2].size()<2):
		return {}
	return row
