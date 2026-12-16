extends RefCounted

# Stateless adapter shared by coordinate helpers. Camera state belongs to the view.
static var mode := str(ProjectSettings.get_setting("ktmcore/spatial","script"))
static var instance:RefCounted

static func bridge() -> RefCounted:
	if mode=="script":
		return null
	if not instance:
		if not ClassDB.class_exists(&"KtmSpatial"):
			push_error("KTM_SPATIAL missing extension")
			return null
		instance = ClassDB.instantiate(&"KtmSpatial")
	return instance

static func check(name:String,actual,expected):
	if actual!=expected:
		push_error("KTM_SPATIAL mismatch "+name)

static func scene() -> RefCounted:
	if mode=="script":
		return null
	if not ClassDB.class_exists(&"KtmSceneMotion"):
		push_error("KTM_SPATIAL missing extension scene motion")
		return null
	return ClassDB.instantiate(&"KtmSceneMotion")
