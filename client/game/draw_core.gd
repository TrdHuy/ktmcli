extends RefCounted

static var mode := str(ProjectSettings.get_setting("ktmcore/draw","script"))
static var mismatches := 0

# Stateful models must be scoped to a panel. Never share a pending claim.
static func create() -> RefCounted:
	if mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmDraw"):
			return ClassDB.instantiate(&"KtmDraw") as RefCounted
		push_error("KTM_DRAW missing extension")
	return null

static func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_DRAW mismatch "+operation)
