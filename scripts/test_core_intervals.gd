extends SceneTree

# The combat durations in combat_intervals.gd against ktmcore interval_ms.
const Intervals = preload("res://src/game/combat_intervals.gd")

func _initialize():
	var mode := "native"
	var core := KtmAid.new()
	var table:Dictionary = core.intervals()
	var constants:Dictionary = (Intervals as Script).get_script_constant_map()
	var failures := 0
	for name in constants:
		if table.get(name)!=constants[name]:
			failures += 1
			push_error("intervals %s: %s != %s"%[name,table.get(name),constants[name]])
	if table.size()!=constants.size():
		failures += 1
		push_error("intervals size: %d != %d"%[table.size(),constants.size()])
	if failures:
		print("FAIL intervals %s %d of %d"%[mode,failures,constants.size()])
		quit(1)
		return
	print("PASS intervals %s %d checks"%[mode,constants.size()])
	quit()
