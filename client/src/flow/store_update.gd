extends RefCounted

# Only the installed build can supply a destination. The catalog may provide
# display text, but neither the catalog nor the button chooses a URL.
static func answer(settings:Dictionary,platform:String,status:Dictionary,intent:Dictionary) -> Dictionary:
	if status.get("reason")!="app_update" or status.get("phase")!="error":
		return {}
	if intent.get("op")!="answer_app_update" or not intent.get("accepted") is bool:
		return {}
	var action := {"quit":true,"store":""}
	if not intent.accepted:
		return action
	var value
	var pattern:String
	match platform:
		"Android":
			value = settings.get("android_store_url")
			pattern = r"\Ahttps://play\.google\.com/store/apps/details\?id=[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+\z"
		"iOS":
			value = settings.get("ios_store_url")
			pattern = r"\Ahttps://apps\.apple\.com/(?:[a-z]{2}/)?app/(?:[A-Za-z0-9-]+/)?id[1-9][0-9]*\z"
		_:
			return action
	if value is String and RegEx.create_from_string(pattern).search(value):
		action.store = value
	return action
