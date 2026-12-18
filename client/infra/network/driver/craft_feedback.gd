extends RefCounted

# 50058 carries only a recipe ID. Retain the selected recipe's profession
# while waiting for completion, even if the UI changes its selection.
var bridge:RefCounted

func _init():
	bridge = KtmInventory.new()

var recipe := -1
var profession := -1

func sent(id:int,owner:int):
	bridge.sent(id,owner)

# The recipe awaiting its result, or -1.
func pending_recipe() -> int:
	return bridge.recipe()

func clear():
	bridge.clear()
	clear_script()

func clear_script():
	recipe = -1
	profession = -1

func finish(body:PackedByteArray,role:Dictionary) -> bool:
	return bridge.finish(body.get_string_from_utf8(),role)
