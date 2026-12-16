extends RefCounted

# The bridge projects the local session into display data. It never issues
# requests or holds a reference to the connection, actor or inventory.
static var mode := str(ProjectSettings.get_setting("ktmcore/commerce","script"))
static var core:RefCounted
static var mismatches := 0

static func bridge() -> RefCounted:
	if not core and mode in ["compare","native"]:
		if ClassDB.class_exists(&"KtmCommerce"):
			core = ClassDB.instantiate(&"KtmCommerce") as RefCounted
		else:
			push_error("KTM_COMMERCE missing extension")
	return core

static func compare(operation:String,actual,expected):
	if actual!=expected:
		mismatches += 1
		push_error("KTM_COMMERCE mismatch "+operation)
