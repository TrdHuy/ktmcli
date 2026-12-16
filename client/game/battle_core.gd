extends RefCounted

static var mode := str(ProjectSettings.get_setting("ktmcore/battle","script"))
static var core:RefCounted
static var mismatches := 0

static func bridge() -> RefCounted:
	if not core and mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmBattle"):
			core = ClassDB.instantiate(&"KtmBattle") as RefCounted
		else:
			push_error("KTM_BATTLE missing extension")
	return core

static func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_BATTLE mismatch "+operation)
