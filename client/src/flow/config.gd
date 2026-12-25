extends RefCounted

# An invalid origin arrives empty: downloads and sign-in then fail visibly
# instead of silently falling back to a different server.
static func read(origin:String) -> Dictionary:
	if origin.is_empty():
		push_error("KTM_ENDPOINT invalid origin")
	return {"origin":origin, "app_version":1}
