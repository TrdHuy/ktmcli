extends RefCounted

# Every address the client contacts derives from one configured origin.
# Unity reads the same kind of entry point from Version.xml and then follows
# the URLs and server addresses that the services return. Moving from a
# loopback tunnel to LAN QA or production only changes this origin and the
# session.json served next to the catalog.
const DEFAULT_ORIGIN := "http://127.0.0.1:41980/"
const SETTING := "ktm_endpoint/origin"
const ARGUMENT := "--ktm-origin="

# Trên web, trang host có thể đặt window.ktmOrigin để tải nội dung cùng
# origin với trang, ví dụ dashboard chuyển tiếp dịch vụ nội dung ở /content/.
const PAGE_KEY := "ktmOrigin"

# Command line first so a desktop run can target another origin without a
# rebuild, then a valid page origin on the web, then the value baked into an
# export, then the local test origin.
static func origin(arguments:PackedStringArray=OS.get_cmdline_user_args(),page:String=page_origin()) -> String:
	for argument in arguments:
		if argument.begins_with(ARGUMENT):
			return argument.substr(ARGUMENT.length())
	if not page.is_empty():
		return page
	var baked = ProjectSettings.get_setting(SETTING,"")
	if baked is String and not baked.is_empty():
		return baked
	return DEFAULT_ORIGIN

static func page_origin() -> String:
	if not OS.has_feature("web"):
		return ""
	var bridge = Engine.get_singleton("JavaScriptBridge")
	var page = bridge.get_interface("window") if bridge else null
	return from_page(page.ktmOrigin if page else null)

# A page value counts only when parse() accepts it as an http(s) base URL.
static func from_page(value) -> String:
	return parse(value).get("base","") if value is String else ""

static func valid_host(host:String) -> bool:
	if host.is_empty() or host.length()>253:
		return false
	if host.begins_with("[") and host.ends_with("]"):
		return host.substr(1,host.length()-2).is_valid_ip_address() and host.contains(":")
	if host.is_valid_ip_address():
		return true
	# Digits and dots that are not a valid IPv4 address never name a host.
	if host.replace(".","").is_valid_int():
		return false
	for label in host.split("."):
		if label.is_empty() or label.length()>63 or label.begins_with("-") or label.ends_with("-"):
			return false
		for c in label:
			if not (c>="a" and c<="z" or c>="A" and c<="Z" or c>="0" and c<="9" or c=="-"):
				return false
	return true

static func valid_port(value) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and int(value)==value and value>=1 and value<=65535

# Accept only http or https base URLs without credentials, query or fragment.
# The result always ends with "/" so relative names can be appended.
static func parse(url:String) -> Dictionary:
	var scheme := ""
	for candidate in ["http","https"]:
		if url.to_lower().begins_with(candidate+"://"):
			scheme = candidate
	if scheme.is_empty():
		return {}
	var rest := url.substr(scheme.length()+3)
	var slash := rest.find("/")
	var authority := rest if slash<0 else rest.substr(0,slash)
	var path := "/" if slash<0 else rest.substr(slash)
	if authority.is_empty() or "@" in authority or "?" in path or "#" in path or "\\" in url or " " in url:
		return {}
	if not path.ends_with("/"):
		path += "/"
	var host := authority
	var port := 443 if scheme=="https" else 80
	var explicit := false
	var split := authority.rfind(":")
	if split>authority.rfind("]"):
		var digits := authority.substr(split+1)
		if not digits.is_valid_int() or not valid_port(digits.to_int()):
			return {}
		host = authority.substr(0,split)
		port = digits.to_int()
		explicit = true
	if not valid_host(host):
		return {}
	var base := "%s://%s%s" % [scheme,authority if explicit else host,path]
	return {"scheme":scheme,"host":host,"port":port,"base":base}

# Socket APIs take a bare IPv6 address.
static func socket_host(host:String) -> String:
	return host.substr(1,host.length()-2) if host.begins_with("[") else host

# Resolve the account service and game host from session.json. Absolute
# service URLs win; otherwise the services share the origin's host and scheme
# on the advertised ports. An empty result rejects the configuration.
static func services(origin_url:String,config:Dictionary) -> Dictionary:
	var base := parse(origin_url)
	if base.is_empty():
		return {}
	var sdk := ""
	var listed = config.get("sdk_url")
	if listed!=null:
		if not listed is String or parse(listed).is_empty():
			return {}
		sdk = parse(listed).base
	elif valid_port(config.get("sdk_port")):
		sdk = "%s://%s:%d/" % [base.scheme,base.host,int(config.sdk_port)]
	else:
		return {}
	var host:String = base.host
	var game = config.get("game_host")
	if game!=null:
		if not game is String or not valid_host(game):
			return {}
		host = game
	return {"sdk":sdk,"game_host":host}
