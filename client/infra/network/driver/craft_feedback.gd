extends RefCounted

# 50058 carries only a recipe ID. Retain the selected recipe's profession
# while waiting for completion, even if the UI changes its selection.
var mode := str(ProjectSettings.get_setting("ktmcore/goods","script"))
var bridge:RefCounted

func _init():
	if mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmInventory"):
			bridge = ClassDB.instantiate(&"KtmInventory")
		if not bridge:
			push_error("KTM_GOODS missing extension for crafting")

var recipe := -1
var profession := -1

func sent(id:int,owner:int):
	if bridge:
		bridge.sent(id,owner)
		if mode=="native":
			return
	recipe = id
	profession = owner

# The recipe awaiting its result, or -1.
func pending_recipe() -> int:
	if bridge and mode=="native":
		return bridge.recipe()
	if bridge and bridge.recipe()!=recipe:
		push_error("KTM_GOODS mismatch craft recipe")
	return recipe

func clear():
	if bridge:
		bridge.clear()
	clear_script()

func clear_script():
	recipe = -1
	profession = -1

func finish(body:PackedByteArray,role:Dictionary) -> bool:
	if not bridge:
		return script_finish(body,role)
	if mode=="native":
		return bridge.finish(body.get_string_from_utf8(),role)
	var shadow := role.duplicate(true)
	var actual:bool = bridge.finish(body.get_string_from_utf8(),shadow)
	var expected := script_finish(body,role)
	if actual!=expected or shadow!=role:
		push_error("KTM_GOODS mismatch craft feedback")
	return expected

func script_finish(body:PackedByteArray,role:Dictionary) -> bool:
	var parts := body.get_string_from_utf8().split(":")
	if parts[0]=="-1":
		clear_script()
		return true
	if parts.size()<3:
		return false
	for i in 3:
		if not parts[i].is_valid_int() or int(parts[i])<-2147483648 or int(parts[i])>2147483647:
			return false
	# This server sends the recipe number. Fall back to the original
	# profession field when there is no matching local request.
	if recipe>0 and int(parts[0])==recipe and profession>0:
		parts[0] = str(profession)
		body = ":".join(parts).to_utf8_buffer()
	clear_script()
	preload("res://infra/network/driver/updates.gd").apply(50057,body,role,{})
	return true
