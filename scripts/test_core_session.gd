extends SceneTree

# Form rules, screen flow, account replies, sign-in decisions and the
# registration / recovery pages.
# compare: the routed calls report any C++ difference as a mismatch error.
# native: the C++ result must equal the original GDScript decision.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Rules = preload("res://app/validation.gd")
const Flow = preload("res://app/flow.gd")
const Access = preload("res://app/access.gd")
const Account = preload("res://infra/network/driver/account.gd")
const SignIn = preload("res://infra/network/driver/sign_in.gd")

const PIECES := ["a","Z","đ","Đ","ỹ","Ỹ","ơ","Ư","ã","Õ","é","1","0","9"," ","  ","\t","\n"," "," ","　",
	"\u0085",".",",","(","*","!","@","_","-","+","１","😀","ñ","ß","́","x","Long","Mon"]
const PHASES := ["guest","lost","authenticating","servers","roster","creation","role_error","loading_villages",
	"entering","playing","disconnected","resource_error"]
const OPS := ["reconnect","exit_game","access","login","server","back_login","role_back","role_exit","new_role",
	"create","select","leave","book","trade","chat","open_bag","confirm_quit","answer","submit_editor",
	"retry_scene_pack","answer_update","answer_app_update","outfit","retry","unknown",""]

var checks := 0
var mode := Core.mode("session")
var rng := RandomNumberGenerator.new()

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	run.call_deferred()

func run():
	assert((Core.stateless("session",&"KtmSession")!=null)==(mode!="script"))
	rng.seed = 4117
	check_rules()
	check_flow()
	check_accounts()
	check_sign_in()
	check_access()
	print("PASS session ",mode," ",checks)
	quit()

func sample() -> String:
	var text := ""
	for i in rng.randi_range(0,14):
		text += PIECES[rng.randi_range(0,PIECES.size()-1)]
	return text

func check_rules():
	var corpus := ["","ĐườngMôn","123456","123456789012","Tên Lạ","12345!","abcdef","abcdefghijklm","  a  b  ",
		"2147483647","2147483648","-2147483648","-2147483649"," +12 ","\t-0\n","00000000000012","+-1","１２",
		"a_b@c.d","ab@cd","a.b@c_d.e","x@y","@@","ab.@c","ab@.c","a@b.c ","AB@CD.EF"]
	for i in 2500:
		corpus.append(sample())
	for text in corpus:
		for bits in 16:
			same(Rules.accepts(text,bits&1!=0,bits&2!=0,bits&4!=0,bits&8!=0),
				Rules.script_accepts(text,bits&1!=0,bits&2!=0,bits&4!=0,bits&8!=0),"accepts "+text.c_escape())
		same(Rules.trimmed(text),Rules.script_trimmed(text),"trimmed "+text.c_escape())
		for bits in 4:
			same(Rules.standardize(text,bits&2!=0,bits&1!=0),Rules.script_standardize(text,bits&2!=0,bits&1!=0),
				"standardize "+text.c_escape())
		same(Rules.number(text),Rules.script_number(text),"number "+text.c_escape())
		same(Rules.email(text),Rules.script_email(text),"email "+text.c_escape())
		same(Rules.name_error(text),Rules.script_name_error(text),"name "+text.c_escape())

func intent() -> Dictionary:
	var result := {"op":OPS[rng.randi_range(0,OPS.size()-1)]}
	match rng.randi_range(0,5):
		0: result.nickname = ["","ĐườngMôn","12345","Tên Lạ","abcdefghijklm",sample()][rng.randi_range(0,5)]
		1: result.village = rng.randi_range(-2,3)
		2: result.role = [0,5,7,-1,5.0][rng.randi_range(0,4)]
		3: result.serial = [0,1,-3,2.0,"4"][rng.randi_range(0,4)]
		4: result.accepted = [true,false,1,null][rng.randi_range(0,3)]
	if result.op=="create" and rng.randi_range(0,1):
		result.nickname = "ĐườngMôn"
		result.village = rng.randi_range(-1,2)
	return result

func check_flow():
	var routed = Flow.new()
	var original = Flow.new()
	original.bridge = null
	for step in 6000:
		if rng.randi_range(0,3)==0:
			var data := {"phase":PHASES[rng.randi_range(0,PHASES.size()-1)],"role":rng.randi_range(0,7)}
			routed.observe(data)
			original.observe(data)
		if rng.randi_range(0,5)==0:
			var wait:String = ["","role_list_sent","server","roster"][rng.randi_range(0,3)]
			routed.login_wait = wait
			original.login_wait = wait
		var request := intent()
		same(routed.decide(request),original.decide(request),"flow %s"%request)
		same([routed.phase,routed.issue,routed.issue_title],[original.phase,original.issue,original.issue_title],
			"flow state %s"%request)

func bytes(text:String) -> PackedByteArray:
	return text.to_utf8_buffer()

func value():
	match rng.randi_range(0,7):
		0: return rng.randi_range(-3,300)
		1: return [0x7fffffff,0x80000000,-0x80000001,0xffffffff,1<<40][rng.randi_range(0,4)]
		2: return bytes(["","-1","-2","-3","-3: 12 ","-3:x","-4","-10","1:2","u1","0","1","2",":"][rng.randi_range(0,13)])
		3: return bytes(sample())
		4: return "text"
		5: return null
		6: return 1.5
	return PackedByteArray([0xff,0xfe])

func fields(limit:int) -> Dictionary:
	var result := {}
	for tag in range(1,limit+1):
		if rng.randi_range(0,4):
			result[tag] = value()
	return result

func check_accounts():
	for kind in ["login","reply","register","change","other"]:
		for i in 800:
			var data := fields(7)
			same(Account.decode(kind,data),Account.script_decode(kind,data),"account %s %s"%[kind,data])

func check_sign_in():
	for i in 1500:
		var login := fields(7)
		if rng.randi_range(0,1):
			login[1] = rng.randi_range(-1,1)
			login[3] = bytes(["","ticket"][rng.randi_range(0,1)])
		var decoded := Account.script_decode("login",login)
		var unavailable := rng.randi_range(0,5)==0
		same(SignIn.login_error(login,decoded,unavailable),SignIn.script_login_error(login,decoded,unavailable),"login %s"%login)
		var reply := fields(5)
		if rng.randi_range(0,1):
			reply = {1:bytes(["u7","-1","-2","-3:","-3: 40","-3:x","-4","-10","-5",":u",""][rng.randi_range(0,10)]),
				2:bytes(["acc","a:b",":"][rng.randi_range(0,2)]),3:rng.randi_range(0,9),
				4:bytes(["0","1","2"][rng.randi_range(0,2)]),5:bytes(["tk","",":"][rng.randi_range(0,2)])}
			if rng.randi_range(0,3)==0:
				reply.erase(rng.randi_range(2,5))
		same(SignIn.verify(reply),SignIn.script_verify(reply),"verify %s"%reply)
		var parts := PackedStringArray()
		for j in rng.randi_range(0,5):
			parts.append(["-1","1","7","u","","0","2","-3",str(rng.randi_range(-12,12))][rng.randi_range(0,8)])
		var expected:String = ["u","7",""][rng.randi_range(0,2)]
		same(SignIn.ticket(parts,expected),SignIn.script_ticket(parts,expected),"ticket %s %s"%[parts,expected])
		var state := {"user":"a","ticket":"b","adult":["0","1","2"][rng.randi_range(0,2)]}
		if rng.randi_range(0,4)==0:
			state.erase(["user","ticket","adult"][rng.randi_range(0,2)])
		same(SignIn.game_request("u1",state,7,61,"s"),SignIn.script_game_request("u1",state,7,61,"s"),"request %s"%state)
	for platform in ["Android","iOS","Linux",""]:
		for model in ["SM-X236B","iPhone10,2","iPhone10,5","iPhone12,1",""]:
			same(SignIn.device_fields(platform,model),SignIn.script_device_fields(platform,model),"device")

func form() -> Dictionary:
	var secrets := ["Abcdefg!","abcdefgh!","ABCDEFGH","Abc!","Abcdefgh(","Pass word1."]
	var secret:String = secrets[rng.randi_range(0,secrets.size()-1)]
	return {"user":["sampleuser","short","ngườidùng1",""][rng.randi_range(0,3)],
		"password":secret,"repeat_password":secret if rng.randi_range(0,4) else "other",
		"email":["a@b.co","a@b","ab.co","a b@c.d","x@y.z\n","@b.co"][rng.randi_range(0,5)],
		"phone":["0912345678","+84 912 345 678","(028) 3823 4567","123","","abc1234567","+1-555-0100"][rng.randi_range(0,6)]}

func check_access():
	var routed = Access.new()
	var original = Access.new()
	original.bridge = null
	# compare runs both paths inside one object and reports differences itself.
	var lead = routed if mode=="compare" else original
	for step in 5000:
		var action:String = ["register","recover","replace","refresh","local","email","complete","clear"][rng.randi_range(0,7)]
		var data := form()
		if action=="local":
			data = {"answer":["","X","ABC"][rng.randi_range(0,2)]}
			if lead.intent in ["register","recover"] and rng.randi_range(0,1):
				data.answer = lead.expected
		elif action=="email":
			data = {"answer":["","  ","wrong","sample"][rng.randi_range(0,3)]}
		if action=="clear":
			routed.clear()
			original.clear()
			continue
		if action=="complete":
			if not lead.sending:
				continue
			var reply:Dictionary = [{},{"code":0,"message":""},
				{"code":200,"message":null,"ticket":null,"expiry":0,"captcha":null},
				{"code":200,"message":null,"ticket":"t","expiry":60,"captcha":"sample".md5_text()},
				{"code":200,"message":"","ticket":null,"expiry":30,"captcha":""},
				{"code":5,"message":"Lỗi máy chủ","ticket":null,"expiry":0,"captcha":null},
				{"code":1,"message":"","network":true}][rng.randi_range(0,6)]
			if mode=="compare":
				checks += 1
				routed.complete(reply)
			else:
				same(routed.complete(reply),original.complete(reply),"complete %s"%reply)
			continue
		if mode=="compare":
			checks += 1
			routed.step(action,data)
			continue
		var draw := rng.randi()
		seed(draw)
		var first:Dictionary = routed.step(action,data)
		seed(draw)
		same(first,original.step(action,data),"access %s %s"%[action,data])
