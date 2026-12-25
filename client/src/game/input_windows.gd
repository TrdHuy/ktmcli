extends RefCounted

const Submission = preload("res://game/submission.gd")
const GIFT := 252
const ITEMS := 50078
const MATERIALS := 50079

# The three dialogs are independent singletons sharing one visible surface.
# Preserve the tag and selection on each dialog, including when a different
# dialog was opened in the same server batch.
var stack := []

func clear():
	stack.clear()

func contains(command:int) -> bool:
	for frame in stack:
		if frame.command==command:
			return true
	return false

func update(windows:Array,goods,items:Dictionary,visible:bool,code:String,scroll:int) -> Dictionary:
	var restore := false
	var changed := false
	if not stack.is_empty():
		if not visible:
			stack.pop_back()
			restore = true
			changed = true
		elif stack.back().command==GIFT:
			stack.back().code = code
		else:
			stack.back().scroll = scroll
	for window in windows:
		var command := 0
		if window.name=="submission":
			command = window.command
			if command not in [ITEMS,MATERIALS]:
				continue
		elif window.name=="UIGiftCode" and window.open:
			command = GIFT
		else:
			continue
		if contains(command):
			continue
		var model := Submission.new()
		if command!=GIFT:
			model.open(window,goods,items)
		restore = false
		stack.append({"command":command,"model":model,"code":"","scroll":0})
		changed = true
	if not changed or stack.is_empty():
		return {}
	var active:Dictionary = stack.back()
	if restore and active.command!=GIFT:
		active.model.sync(goods)
	return active
