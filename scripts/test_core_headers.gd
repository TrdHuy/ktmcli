extends SceneTree

# Wallet captions, gain notices and role name plates from ktmcore
# state/headers against the GDScript originals with seeded inputs.
const Wallet = preload("res://src/game/wallet.gd")
const WalletOld = preload("../out/baseline/game/wallet.gd")
const Headers = preload("res://src/game/role_headers.gd")
const HeadersOld = preload("../out/baseline/game/role_headers.gd")
const RUNS := 4000

var mode := "native"
var checks := 0
var failures := 0

func expect(actual,expected,label:String):
	checks += 1
	if actual!=expected:
		failures += 1
		if failures<=5:
			push_error("headers %s: %s != %s"%[label,actual,expected])

func amount(rng:RandomNumberGenerator) -> int:
	match rng.randi_range(0,4):
		0: return rng.randi_range(0,9999)
		1: return rng.randi_range(0,99999999)
		2: return rng.randi_range(0,1<<40)
		3: return [0,10000,100000000,100010001,123456789012][rng.randi_range(0,4)]
	return rng.randi_range(-5,5)

func _initialize():
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	for run in RUNS:
		var funds := [amount(rng),amount(rng),amount(rng),amount(rng)]
		expect(Wallet.labels(funds),WalletOld.script_labels(funds),"labels")
		var notices := ["Thông báo"]
		for i in 3:
			notices.append({"currency":rng.randi_range(0,3),"amount":amount(rng)})
		expect(Wallet.messages(notices),WalletOld.script_messages(notices),"messages")
		var current := rng.randi_range(-10,5000)
		var maximum := rng.randi_range(-3,5000)
		expect(Headers.percent(current,maximum),HeadersOld.script_percent(current,maximum),"percent")
		var mantles := []
		for i in rng.randi_range(0,6):
			mantles.append({"ID":i,"RoleValue":[0.5,1.0,2.5,10.0,100.0,7.0][rng.randi_range(0,5)]})
		var wealth := rng.randi_range(0,2000000)
		expect(Headers.mantle(wealth,mantles),HeadersOld.script_mantle(wealth,mantles),"mantle")
		var offices := []
		for i in rng.randi_range(0,6):
			offices.append({"ID":rng.randi_range(-1,8),"Name":"o%d"%i})
		var rank := rng.randi_range(-1,8)
		expect(Headers.office(rank,offices),HeadersOld.script_office(rank,offices),"office")
		var player := {16:rng.randi_range(0,900),17:rng.randi_range(-1,900),18:rng.randi_range(0,900),
			19:rng.randi_range(0,900)*rng.randi_range(0,1),54:rng.randi_range(0,1)==1,
			2:"Tên %d"%run,57:"Danh" if rng.randi_range(0,1) else 7,58:"Bang" if rng.randi_range(0,1) else null}
		if rng.randi_range(0,3)==0:
			player.erase(16)
		var state := {"focus":Vector2(rng.randi_range(0,4000),rng.randi_range(0,4000)),"zoom":[1.0,0.75,1.25,0.5][rng.randi_range(0,3)]}
		var pos := Vector2(rng.randi_range(0,4000),rng.randi_range(0,4000))
		var flags := [rng.randi_range(0,1)==1,rng.randi_range(0,1)==1,rng.randi_range(0,1)==1,rng.randi_range(0,1)==1]
		expect(Headers.plate(player,pos,state,flags),HeadersOld.script_plate(player,pos,state,flags),"plate")
	if failures:
		print("FAIL headers %s %d of %d checks"%[mode,failures,checks])
		quit(1)
		return
	print("PASS headers %s %d checks"%[mode,checks])
	quit()
