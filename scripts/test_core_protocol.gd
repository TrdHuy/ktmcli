extends SceneTree

# Result names, guild and family title rule, and the map conversion target.
const Core = preload("res://infra/network/driver/core_mode.gd")
const Codes = preload("res://infra/network/driver/result_codes.gd")
const GroupName = preload("res://infra/network/driver/group_name.gd")
const Conversion = preload("res://infra/network/driver/map_conversion.gd")

var checks := 0

func same(actual,expected,label:String):
	checks += 1
	assert(actual==expected,"%s %s != %s"%[label,actual,expected])

func _initialize():
	run.call_deferred()

func run():
	var mode := Core.mode("protocol")
	assert((Core.stateless("protocol",&"KtmProtocol")!=null)==(mode!="script"))
	same(Codes.verify(),true,"codes")
	for title in ["","   ","Hoa Sơn","123","_","-+-","𝐀𝐁𝐂","𝟙","a𝐀","ㄱ","́","!@#","٣","Ⅻ","Đ","‍","中文"]:
		same(GroupName.has_word(title),GroupName.script_has_word(title),"word "+title)
	check_conversion()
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
				var reference := Conversion.new()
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
