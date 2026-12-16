extends RefCounted

static var mode := str(ProjectSettings.get_setting("ktmcore/service_io","script"))
static var shared:RefCounted

# Only stateless encoders and response policy can use the shared instance.
static func policy() -> RefCounted:
	if mode!="script" and not shared:
		shared = create()
	return shared

static func create() -> RefCounted:
	if mode=="script":
		return null
	if not ClassDB.class_exists(&"KtmRequests"):
		push_error("KTM_REQUESTS missing extension")
		return null
	return ClassDB.instantiate(&"KtmRequests")

static func check(name:String,actual,expected):
	if actual!=expected:
		push_error("KTM_REQUESTS mismatch "+name)
