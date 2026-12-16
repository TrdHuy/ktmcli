extends RefCounted

static func read() -> Dictionary:
	var origin := "http://" + qa_host() + ":41980/"
	return {"origin":origin, "app_version":1}

# Physical iPhone QA only. The simulator and other platforms keep loopback.
static func qa_host() -> String:
	var host := OS.get_environment("KTM_QA_HOST")
	if OS.get_name()=="iOS" and host.is_valid_ip_address() and host.begins_with("192.168.") and host.count(".")==3:
		return host
	return "127.0.0.1"
