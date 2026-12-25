extends SceneTree

const Portal = preload("res://src/infra/network/driver/recharge_portal.gd")
const Frames = preload("res://tests/social_wire.gd")
const Session = preload("res://src/infra/network/session.gd")

func _initialize():
	verify.call_deferred()

func verify():
	for good in ["http://192.168.1.9/nap.php","https://id.example.net:8443/a-b/nap.php"]:
		assert(Portal.page(good)==good)
	for bad in [null,1,"","http://id.example.net/nap.php","nap.php","ftp://h/x","http://h","http://u:p@h/x","http://h/x?a=1","http://h/x#f","http://h/x y","javascript://h/x"]:
		assert(Portal.page(bad)=="", str(bad))
		assert(Portal.address(bad,"a","b")=="")
	var page := "https://id.example.net/nap.php"
	var url := Portal.address(page,"tên??>>","t+/o~~~")
	var query := url.trim_prefix(page+"?data=")
	assert(query!=url and not "+" in query and not "/" in query and not "=" in query)
	assert(Marshalls.base64_to_utf8(query.uri_decode())=="tên??>>;t+/o~~~")
	assert(Portal.address(page,"","t")=="" and Portal.address(page,"a","")=="")

	# Reply 50200 -> prompt -> accepted -> the configured page, and nothing else.
	var session := Session.new()
	var driver = session.driver
	root.add_child(session)
	var opened := []
	driver.opener = func(target:String):
		opened.append(target)
		return OK
	driver.active = true
	driver.role_id = 9
	session.phase = "playing"
	driver.sdk_token = "secret"
	driver.ingest(Frames.frame(50200,"1:other".to_utf8_buffer()))
	assert(driver.prompts.is_empty() and driver.recharge_account=="")
	driver.ingest(Frames.frame(50200,"-1:acc:x".to_utf8_buffer()))
	assert(driver.prompts.size()==1 and driver.prompts[0].has("top_up"))
	assert(not str(driver.prompts).contains("acc:") and not str(session.snapshot()).contains("secret"))
	session.perform("shop",{"action":"top_up"})
	assert(opened.is_empty() and driver.tips.pop_back()==Portal.MISSING)
	driver.settings.recharge_url = page
	session.perform("shop",{"action":"top_up"})
	assert(opened==[Portal.address(page,"acc","secret")])
	driver.prompts.clear()
	driver.opener = func(_target): return ERR_UNAVAILABLE
	session.perform("shop",{"action":"top_up"})
	assert(driver.prompts.size()==1 and driver.prompts[0][3]=="Nạp tiền" and page in driver.prompts[0][4])
	assert(not "secret" in driver.prompts[0][4])
	driver.prompts.clear()
	driver.sdk_token = ""
	session.perform("shop",{"action":"top_up"})
	assert(driver.prompts.size()==1 and opened.size()==1)
	session.free()
	print("PASS recharge portal")
	quit()
