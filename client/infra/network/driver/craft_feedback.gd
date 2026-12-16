extends RefCounted

# 50058 carries only a recipe ID. Retain the selected recipe's profession
# while waiting for completion, even if the UI changes its selection.
var recipe := -1
var profession := -1

func sent(id:int,owner:int):
	recipe = id
	profession = owner

func clear():
	recipe = -1
	profession = -1

func finish(body:PackedByteArray,role:Dictionary) -> bool:
	var parts := body.get_string_from_utf8().split(":")
	if parts[0]=="-1":
		clear()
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
	clear()
	preload("res://infra/network/driver/updates.gd").apply(50057,body,role,{})
	return true
