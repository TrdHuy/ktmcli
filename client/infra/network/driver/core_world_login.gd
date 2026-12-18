extends RefCounted

const SignIn = preload("res://infra/network/driver/sign_in.gd")
const Route = preload("res://infra/network/driver/server_switch.gd")
var bridge := KtmWorldLogin.new()

func authorize(verified:Dictionary,server:int,protocol:int,device:String) -> String:
	return bridge.authorize(verified.uid,verified.account,verified.mode,verified.ticket,verified.timestamp,server,protocol,device)

func token(reply:String,user:String,parsed:Dictionary,protocol:int,suffix:String,device:String) -> Dictionary:
	var plan:Dictionary = bridge.receive(20,reply,0)
	# WorldLogin starts at home. A previously redirected session uses the
	# existing host route instead of replacing the suffix with a home route.
	if suffix!=Route.HOME and not parsed.has("error") and plan.get("next",0)==100:
		plan.body = SignIn.game_request(user,parsed,-1,protocol,suffix,device)
	return plan

func authenticated(reply:String,now:int) -> Dictionary:
	return bridge.receive(100,reply,now)

func roster(reply:String) -> Dictionary:
	return bridge.receive(101,reply,0)
