extends SceneTree

# Result names, guild and family title rule, and the map conversion target.
const Codes = preload("res://src/infra/network/driver/result_codes.gd")
const GroupName = preload("res://src/infra/network/driver/group_name.gd")
const GroupNameOld = preload("../out/baseline/infra/network/driver/group_name.gd")
const Conversion = preload("res://src/infra/network/driver/map_conversion.gd")
const ConversionOld = preload("../out/baseline/infra/network/driver/map_conversion.gd")

var checks := 0

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	run.call_deferred()

func run():
	var mode := "native"
	same(Codes.verify(),true,"codes")
	for title in ["","   ","Hoa Sơn","123","_","-+-","𝐀𝐁𝐂","𝟙","a𝐀","ㄱ","́","!@#","٣","Ⅻ","Đ","‍","中文"]:
		same(GroupName.has_word(title),GroupNameOld.script_has_word(title),"word "+title)
	check_conversion()
	check_replies()
	print("PASS protocol ",mode," ",checks)
	quit()

func check_conversion():
	var payloads := ["9:21:100:200:0:0","9:21:100:200:0:1","9:21:100:200:0","9:0:1:1:0:0","9:21:-1:5:0:0",
		"8:21:1:1:0:0","9:21:1:1:0:2147483648","9:21:1:1:0:-2147483648","9:21:1:1:x:0","9:+21:1:1:0:0",
		"9: 21:1:1:0:0","9:21:1:1:0:01","","::::::","9:21:1:1:0:0:"]
	for payload in payloads:
		for role in [9,0]:
			for filled in [true,false]:
				var conversion := Conversion.new()
				var character := {16:1,17:2,18:3,19:4,20:5,21:6} if filled else {}
				var reference := ConversionOld.new()
				var expected_character := character.duplicate()
				var expected:Dictionary = reference.script_target(payload.to_utf8_buffer(),role,expected_character)
				var actual := conversion.target(payload.to_utf8_buffer(),role,character)
				same(actual,expected,"target "+payload)
				same(character,expected_character,"restore "+payload)
				same(conversion.waiting,reference.waiting,"waiting "+payload)
				# A second notice waits for the session to clear the flag.
				same(conversion.target(payload.to_utf8_buffer(),role,character).is_empty(),
					reference.waiting or expected.is_empty(),"repeat "+payload)
				conversion.waiting = false
				var again := conversion.target(payload.to_utf8_buffer(),role,character)
				same(again.is_empty(),expected.is_empty(),"after reset "+payload)

func check_replies():
	var Proto = preload("res://src/infra/network/driver/proto.gd")
	for code in range(-3,8):
		for place in [[12,100,200,3],[0,1,1,0],[12,-1,5,0],[12,5,-1,0],[12,0,0,0]]:
			for owner in [9,8]:
				var row := {1:owner,2:4,3:place[0],4:place[1],5:place[2],6:place[3],7:code,8:4000000000}
				var body := Proto.encode("scmap_change",row)
				same(Conversion.reply(body,9),ConversionOld.script_reply(Proto.unwrap(body),9),"reply %s"%row)
	for body in [PackedByteArray(),PackedByteArray([255]),PackedByteArray([8]),PackedByteArray([16,1]),PackedByteArray([8,9])]:
		same(Conversion.reply(body,9),ConversionOld.script_reply(Proto.unwrap(body),9),"raw %s"%body)
	var scene := Proto.encode("scmap_change",{1:9,3:12,4:100,5:200,6:3,7:-1})
	same(Conversion.reply(scene,9),{"release":true,"scene":[12,100,200,3]},"scene")
	same(Conversion.reply(Proto.encode("scmap_change",{1:9,3:12,7:5,8:7}),9),{"release":false,"rejection":[7,12]},"rejection")
	same(Conversion.reply(Proto.encode("scmap_change",{1:9,7:2}),9),{"release":true,"error":2},"refusal")
