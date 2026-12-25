extends SceneTree

# One configured origin decides every address: catalog and session.json at the
# origin, the account service and game host derived from session.json, and
# TCP to a real host name or address instead of a fixed loopback.
const Endpoint = preload("res://src/infra/network/driver/endpoint.gd")
const Link = preload("res://src/infra/network/driver/link.gd")
const CoreLink = preload("res://src/infra/network/driver/core_link.gd")

func _initialize():
	var cases := {
		"http://127.0.0.1:41980/":["http","127.0.0.1",41980,"http://127.0.0.1:41980/"],
		"http://192.168.1.175:42980":["http","192.168.1.175",42980,"http://192.168.1.175:42980/"],
		"https://cdn.example.vn/ktm/v2":["https","cdn.example.vn",443,"https://cdn.example.vn/ktm/v2/"],
		"HTTPS://Game-1.Example.vn:8443/":["https","Game-1.Example.vn",8443,"https://Game-1.Example.vn:8443/"],
		"http://[::1]:8080/a/":["http","[::1]",8080,"http://[::1]:8080/a/"],
	}
	for url in cases:
		var got := Endpoint.parse(url)
		var want:Array = cases[url]
		assert([got.scheme,got.host,got.port,got.base]==want, url)
	for bad in ["","ftp://x/","http://","http://user:pw@host/","http://host:0/","http://host:65536/",
			"http://host/?q=1","http://host/#f","http://-bad.vn/","http://a..b/","http://[1.2.3.4]/",
			"http://host name/","http://1.2.3/","http://12/","http://host\\x/","//host/","http://host:80x/"]:
		assert(Endpoint.parse(bad).is_empty(), bad)
	assert(Endpoint.socket_host("[::1]")=="::1" and Endpoint.socket_host("10.0.0.2")=="10.0.0.2")

	# Precedence: command line, page origin on the web, baked export setting, then the local test origin.
	assert(Endpoint.origin(PackedStringArray())==Endpoint.DEFAULT_ORIGIN)
	ProjectSettings.set_setting(Endpoint.SETTING,"https://prod.example.vn/")
	assert(Endpoint.origin(PackedStringArray())=="https://prod.example.vn/")
	assert(Endpoint.origin(PackedStringArray(["--x","--ktm-origin=http://10.1.2.3:41980/"]))=="http://10.1.2.3:41980/")
	# A valid window.ktmOrigin wins over the baked value. Invalid ones are ignored.
	assert(Endpoint.from_page("http://host:8798/content")=="http://host:8798/content/")
	assert(Endpoint.from_page("https://dash.example.vn/")=="https://dash.example.vn/")
	for bad in [null,5,"","/content/","ftp://host/","http://user@host/","http://host/?x=1","javascript:alert(1)"]:
		assert(Endpoint.from_page(bad)=="", str(bad))
	assert(Endpoint.page_origin()=="")
	assert(Endpoint.origin(PackedStringArray(),Endpoint.from_page("http://192.168.1.24:8727/content/"))=="http://192.168.1.24:8727/content/")
	assert(Endpoint.origin(PackedStringArray(),Endpoint.from_page("ftp://x/"))=="https://prod.example.vn/")
	assert(Endpoint.origin(PackedStringArray(["--ktm-origin=http://10.1.2.3:41980/"]),"http://h/")=="http://10.1.2.3:41980/")
	ProjectSettings.set_setting(Endpoint.SETTING,"")
	var services = preload("res://src/infra/services.gd").new()
	assert(services.origin()==Endpoint.DEFAULT_ORIGIN)
	assert(preload("res://app/boot/config.gd").read(services.origin())=={"origin":Endpoint.DEFAULT_ORIGIN,"app_version":1})
	services.free()

	# Services share the origin host on advertised ports unless session.json
	# names them, which is all a production rollout needs to change.
	var lan := "http://192.168.1.175:42980/"
	assert(Endpoint.services(lan,{"sdk_port":41970,"game_port":41911})=={"sdk":"http://192.168.1.175:41970/","game_host":"192.168.1.175"})
	assert(Endpoint.services("https://cdn.example.vn/",{"sdk_url":"https://sdk.example.vn/api","game_host":"gs1.example.vn"})
		=={"sdk":"https://sdk.example.vn/api/","game_host":"gs1.example.vn"})
	assert(Endpoint.services("https://[2001:db8::1]/",{"sdk_port":443})=={"sdk":"https://[2001:db8::1]:443/","game_host":"[2001:db8::1]"})
	for bad in [{}, {"sdk_port":0}, {"sdk_url":"ftp://x/"}, {"sdk_url":5}, {"sdk_port":1,"game_host":"bad host"}, {"sdk_port":1,"game_host":3}]:
		assert(Endpoint.services(lan,bad).is_empty(), str(bad))
	assert(Endpoint.services("nope",{"sdk_port":1}).is_empty())

	# TCP reaches a non-loopback address and resolves a host name.
	var lan_ip := ""
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address() and not ":" in address and not address.begins_with("127."):
			lan_ip = address
	var hosts := ["localhost"]
	if not lan_ip.is_empty():
		hosts.append(lan_ip)
	var native := ClassDB.class_exists(&"KtmTransport")
	for host in hosts:
		# Listen only on the LAN address, so a client that ignores the host
		# and dials loopback is refused.
		var server := TCPServer.new()
		assert(server.listen(0,"*" if host=="localhost" else host)==OK)
		var port := server.get_local_port()
		for kind in ([Link,CoreLink] if native else [Link]):
			var link = kind.new()
			assert(not link.open(port,0,""))
			assert(link.open(port,0,host), host)
			var accepted = null
			for i in 400:
				link.poll(i)
				if server.is_connection_available():
					accepted = server.take_connection()
				if accepted and link.state==Link.State.OPEN:
					break
				OS.delay_msec(5)
			assert(accepted!=null and link.state==Link.State.OPEN, host)
			assert(link.remote=="%s:%d"%[host,port], link.remote)
			link.close()
			accepted.disconnect_from_host()
		server.stop()
	print("PASS endpoint %s hosts=%d native=%s" % [Engine.get_version_info().string,hosts.size(),native])
	quit()
