extends SceneTree

# Form rules, screen flow, account replies, sign-in decisions and the
# registration / recovery pages.
# compare: the routed calls report any C++ difference as a mismatch error.
# native: the C++ result must equal the original GDScript decision.
const Rules = preload("res://src/flow/validation.gd")
const RulesOld = preload("../out/baseline/app/validation.gd")
const Flow = preload("res://src/flow/session_rules.gd")
const FlowOld = preload("../out/baseline/app/flow.gd")
const Access = preload("res://src/flow/access.gd")
const AccessOld = preload("../out/baseline/app/access.gd")
const Account = preload("res://src/infra/network/driver/account.gd")
const AccountOld = preload("../out/baseline/infra/network/driver/account.gd")
const SignIn = preload("res://src/infra/network/driver/sign_in.gd")
const SignInOld = preload("../out/baseline/infra/network/driver/sign_in.gd")

const PIECES := ["a","Z","đ","Đ","ỹ","Ỹ","ơ","Ư","ã","Õ","é","1","0","9"," ","  ","\t","\n"," "," ","　",
	"\u0085",".",",","(","*","!","@","_","-","+","１","😀","ñ","ß","́","x","Long","Mon"]
const PHASES := ["guest","lost","authenticating","servers","roster","creation","role_error","loading_villages",
	"entering","playing","disconnected","resource_error"]
const OPS := ["reconnect","exit_game","access","login","server","back_login","role_back","role_exit","new_role",
	"create","select","leave","book","trade","chat","open_bag","confirm_quit","answer","submit_editor",
	"retry_scene_pack","answer_update","answer_app_update","outfit","retry","unknown",""]

var checks := 0
var mode := "native"
var rng := RandomNumberGenerator.new()

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	run.call_deferred()

func run():
	rng.seed = 4117
	check_rules()
	check_flow()
	check_accounts()
	check_sign_in()
	check_access()
	check_ingest()
	check_accounts_requests()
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
				RulesOld.script_accepts(text,bits&1!=0,bits&2!=0,bits&4!=0,bits&8!=0),"accepts "+text.c_escape())
		same(Rules.trimmed(text),RulesOld.script_trimmed(text),"trimmed "+text.c_escape())
		for bits in 4:
			same(Rules.standardize(text,bits&2!=0,bits&1!=0),RulesOld.script_standardize(text,bits&2!=0,bits&1!=0),
				"standardize "+text.c_escape())
		same(Rules.number(text),RulesOld.script_number(text),"number "+text.c_escape())
		same(Rules.email(text),RulesOld.script_email(text),"email "+text.c_escape())
		same(Rules.name_error(text),RulesOld.script_name_error(text),"name "+text.c_escape())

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
	var original = FlowOld.new()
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
			same(Account.decode(kind,data),AccountOld.script_decode(kind,data),"account %s %s"%[kind,data])

func check_sign_in():
	for i in 1500:
		var login := fields(7)
		if rng.randi_range(0,1):
			login[1] = rng.randi_range(-1,1)
			login[3] = bytes(["","ticket"][rng.randi_range(0,1)])
		var decoded := AccountOld.script_decode("login",login)
		var unavailable := rng.randi_range(0,5)==0
		same(SignIn.login_error(login,decoded,unavailable),SignInOld.script_login_error(login,decoded,unavailable),"login %s"%login)
		var reply := fields(5)
		if rng.randi_range(0,1):
			reply = {1:bytes(["u7","-1","-2","-3:","-3: 40","-3:x","-4","-10","-5",":u",""][rng.randi_range(0,10)]),
				2:bytes(["acc","a:b",":"][rng.randi_range(0,2)]),3:rng.randi_range(0,9),
				4:bytes(["0","1","2"][rng.randi_range(0,2)]),5:bytes(["tk","",":"][rng.randi_range(0,2)])}
			if rng.randi_range(0,3)==0:
				reply.erase(rng.randi_range(2,5))
		same(SignIn.verify(reply),SignInOld.script_verify(reply),"verify %s"%reply)
		var parts := PackedStringArray()
		for j in rng.randi_range(0,5):
			parts.append(["-1","1","7","u","","0","2","-3",str(rng.randi_range(-12,12))][rng.randi_range(0,8)])
		var expected:String = ["u","7",""][rng.randi_range(0,2)]
		same(SignIn.ticket(parts,expected),SignInOld.script_ticket(parts,expected),"ticket %s %s"%[parts,expected])
		var state := {"user":"a","ticket":"b","adult":["0","1","2"][rng.randi_range(0,2)]}
		if rng.randi_range(0,4)==0:
			state.erase(["user","ticket","adult"][rng.randi_range(0,2)])
		same(SignIn.game_request("u1",state,7,61,"s","dev"),SignInOld.script_game_request("u1",state,7,61,"s","dev"),"request %s"%state)
	for platform in ["Android","iOS","Linux",""]:
		for model in ["SM-X236B","iPhone10,2","iPhone10,5","iPhone12,1",""]:
			same(SignIn.device_fields(platform,model),SignInOld.script_device_fields(platform,model),"device")

func form() -> Dictionary:
	var secrets := ["Abcdefg!","abcdefgh!","ABCDEFGH","Abc!","Abcdefgh(","Pass word1."]
	var secret:String = secrets[rng.randi_range(0,secrets.size()-1)]
	return {"user":["sampleuser","short","ngườidùng1",""][rng.randi_range(0,3)],
		"password":secret,"repeat_password":secret if rng.randi_range(0,4) else "other",
		"email":["a@b.co","a@b","ab.co","a b@c.d","x@y.z\n","@b.co"][rng.randi_range(0,5)],
		"phone":["0912345678","+84 912 345 678","(028) 3823 4567","123","","abc1234567","+1-555-0100"][rng.randi_range(0,6)]}

func check_access():
	var routed = Access.new()
	var original = AccessOld.new()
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

# Frame routing at the head of driver/session.gd ingest(): stop, switch,
# release, awaited reply, inventory or gameplay, timing and gate acknowledgement.
func check_ingest():
	var driver = preload("res://src/infra/network/driver/session.gd").new()
	var original = preload("../out/baseline/infra/network/driver/session.gd").new()
	var switch_command:int = driver.ServerSwitch.COMMAND
	var commands := [23,112,613,104,105,106,130,switch_command,675,101,999,50071]
	for batch in 3000:
		var expected:int = [-1,104,105,106,101,23][rng.randi_range(0,5)]
		driver.role_id = rng.randi_range(1,9)
		var router = ClassDB.instantiate(&"KtmIngest") if ClassDB.class_exists(&"KtmIngest") else null
		if router:
			router.setup(expected,driver.role_id,switch_command,675)
		var reply = null
		for i in rng.randi_range(1,6):
			driver.active = rng.randi_range(0,2)==0
			driver.transfer = rng.randi_range(0,4)==0
			driver.route.pending = rng.randi_range(0,9)==0
			driver.parser.failed = rng.randi_range(0,9)==0
			var command:int = commands[rng.randi_range(0,commands.size()-1)]
			if command==expected and rng.randi_range(0,1):
				command = expected
			var body:PackedByteArray = (str(driver.role_id) if rng.randi_range(0,1) else ["1:2","x",""][rng.randi_range(0,2)]).to_utf8_buffer()
			for key in ["role_id","active","transfer"]:
				original.set(key,driver.get(key))
			original.route.pending = driver.route.pending
			original.parser.failed = driver.parser.failed
			var decision:Array = original.script_route(command,body,expected,reply)
			if router:
				same(router.route(command,body,driver.active,driver.route.pending,driver.transfer,driver.parser.failed),
					decision,"ingest %d expected %d"%[command,expected])
			else:
				checks += 1
			if decision[0]==driver.Target.REPLY:
				reply = body
	driver.free()
	original.free()

# SDK account forms and replies: the core keeps the recovery token, GDScript
# keeps recovery_ticket. Both see the same actions and server rows.
func check_accounts_requests():
	if mode=="script":
		return
	var driver = preload("res://src/infra/network/driver/session.gd").new()
	var accounts := KtmAccounts.new()
	var original = preload("../out/baseline/infra/network/driver/session.gd").new()
	var data := {"user":"sample01","password":"test & only","email":"qa@example.org","phone":"+123456789","answer":"123456"}
	var rows := [{},{1:200,3:"tok".to_utf8_buffer(),4:60},{1:200},{1:5,2:"Sai".to_utf8_buffer()},{1:0},{1:"x"},
		{1:200,3:"",4:30,5:"c".to_utf8_buffer()}]
	for step in 3000:
		var action:String = ["cancel","register","recover","email","replace","other"][rng.randi_range(0,5)]
		var post:Dictionary = accounts.prepare(action,data)
		var plan:Dictionary = original.account_plan(action,data)
		same(driver.core_plan(action,post),plan,"account form %s"%action)
		if plan.has("reply"):
			continue
		var row:Dictionary = rows[rng.randi_range(0,rows.size()-1)]
		driver.sdk_unavailable = row.is_empty() and rng.randi_range(0,1)==0
		original.sdk_unavailable = driver.sdk_unavailable
		same(driver.account_reply(action,accounts.complete(post.revision,row,driver.sdk_unavailable)),
			original.account_finish(action,row),"account reply %s %s"%[action,row])
	driver.free()
	original.free()
