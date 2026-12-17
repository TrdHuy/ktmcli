extends RefCounted

static var mode := str(ProjectSettings.get_setting("ktmcore/roles","script"))
static var parser:RefCounted

static func create() -> RefCounted:
	if mode=="script":
		return null
	if not ClassDB.class_exists(&"KtmRoles"):
		push_error("KTM_ROLES missing extension")
		return null
	return ClassDB.instantiate(&"KtmRoles")

static func shared() -> RefCounted:
	if mode!="script" and not parser:
		parser = create()
	return parser

static func check(part:String,actual,expected):
	if actual!=expected:
		push_error("KTM_ROLES mismatch "+part)
