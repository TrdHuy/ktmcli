extends RefCounted

static func read() -> Dictionary:
	var origin := "http://127.0.0.1:41980/"
	if OS.get_name() == "iOS" and OS.has_environment("KTM_QA_ORIGIN"):
		origin = OS.get_environment("KTM_QA_ORIGIN").trim_suffix("/") + "/"
	return {"origin":origin, "app_version":1}
