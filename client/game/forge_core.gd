extends RefCounted

# Each operation projects the live selection. Stale-owner and inventory checks
# stay in the panel before submit. Neither runtime sends an order here.
static var mode := str(ProjectSettings.get_setting("ktmcore/forge","script"))
static var core:RefCounted
static var mismatches := 0

static func bridge() -> RefCounted:
	if not core and mode in ["native","compare"]:
		if ClassDB.class_exists(&"KtmForge"):
			core = ClassDB.instantiate(&"KtmForge") as RefCounted
		else:
			push_error("KTM_FORGE missing extension")
	return core

static func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_FORGE mismatch "+operation)
