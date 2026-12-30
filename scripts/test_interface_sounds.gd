extends SceneTree
# Âm giao diện và nhịp rung (KiemTheMobile#416): đọc gói âm, luật phát theo am.json, đường từ ui tới loa và máy, hai cài đặt nhớ trên máy.
# WAV ở đây tự sinh nên chạy được trong CI. Thêm `-- --pack=<am.zip>` để kiểm và đo gói thật.
const Kit = preload("res://src/infra/content/interface_kit.gd")
const Library = preload("res://src/infra/content/library.gd")
const Speakers = preload("res://src/infra/content/speakers.gd")
const Wave = preload("res://src/infra/content/wave_data.gd")
const Services = preload("res://src/infra/services.gd")
const Device = preload("res://src/infra/device.gd")
const Client = preload("res://src/client_app.gd")
const InfraFakes = preload("res://src/infra/tests/contract_test.gd")
const UiFakes = preload("res://src/ui/tests/contract_test.gd")
const Actions = preload("res://src/ui/contract/actions.gd")
const RULES := {"jade_click":{"tep":["jade_click_1.wav","jade_click_2.wav","jade_click_3.wav"],"gain_db":-6,"toi_da":2,"cach_ms":0,"lech_cao_do":0.05},
	"wooden_knock":{"tep":["wooden_knock_1.wav"],"gain_db":0,"toi_da":1,"cach_ms":60000,"lech_cao_do":0}}

class Machine extends InfraFakes.FakeDevice:
	func launch() -> Client.Infra.Launch:
		var result := super()
		result.origin = "http://127.0.0.1/"
		return result

var base := OS.get_temp_dir()+"/ktm-interface-sounds-%d"%OS.get_process_id()
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func run():
	DirAccess.make_dir_recursive_absolute(base)
	check_pack()
	check_rules()
	check_route()
	check_feel()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--pack="):
			measure(argument.trim_prefix("--pack="))
	for name in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(name))
	DirAccess.remove_absolute(base)
	print("FAIL interface sounds %d"%failures if failures else "PASS interface sounds: pack, takes, limits, spacing, level, wiring, vibration and saved feel")
	quit(int(failures>0))

func tone() -> PackedByteArray:
	var samples := PackedFloat32Array()
	samples.resize(4800)
	return Wave.mono16(samples,48000)

func pack(rules,skip:="",broken:="") -> String:
	var path := base.path_join("am-%d.zip"%DirAccess.get_files_at(base).size())
	var zip := ZIPPacker.new()
	zip.open(path)
	var files := {"am.json":JSON.stringify({"schema":"kiemthe.ui.am.v1","am":rules}).to_utf8_buffer(),"manifest.json":"{}".to_utf8_buffer()}
	for name in RULES:
		for file in RULES[name].tep:
			if file!=skip:
				files[file] = "hỏng".to_utf8_buffer() if file==broken else tone()
	for file in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

# Bảng Library.take() trả khi máy có gói này.
func taken(path:String) -> Dictionary:
	var library := Library.new()
	library.packs.assets = {"sounds":{"click":AudioStreamWAV.new()},"visuals":{"kit":Kit.read({"am":path})}}
	var result := library.take()
	library.free()
	return result

func check_pack():
	check("am" in Kit.EXTRAS,"gói âm phải được tải")
	var data := taken(pack(RULES))
	check(data.cues.keys()==RULES.keys() and data.visuals.kit.am.has("jade_click"),"gói không có ui.json vẫn đọc được")
	check(data.sounds.size()==5 and data.sounds.has("click") and data.sounds["jade_click_2.wav"].get_length()>0,"đủ clip, giữ tiếng của gói cũ")
	for path in [pack(RULES,"jade_click_2.wav"),pack(RULES,"","jade_click_2.wav")]:
		check(taken(path).cues.keys()==["wooden_knock"],"âm thiếu hay hỏng một tệp thì chỉ bỏ âm đó")
	for rules in [null,[],{"jade_click":3},{"jade_click":{"tep":["jade_click_1.wav"]}},{"jade_click":RULES.jade_click.merged({"cach_ms":"a"},true)}]:
		data = taken(pack(rules))
		check(data.cues.is_empty() and data.visuals.kit.am.is_empty() and data.sounds.keys()==["click"],"am.json sai thì coi như không có gói âm: %s"%[rules])
	var library := Library.new()
	library.packs.assets = {"sounds":{"click":null},"visuals":{}}
	check(not library.take().has("cues"),"máy chưa có gói âm")
	library.free()

func check_rules():
	var data := taken(pack(RULES))
	var speakers := Speakers.new()
	root.add_child(speakers)
	var cues = speakers.cues
	var nodes := speakers.get_child_count()+cues.get_child_count()
	var loud := func(): return cues.channels.filter(func(player): return player.playing).size()
	speakers.play("click",100)
	check(loud.call()==0,"chưa mở nội dung thì im")
	speakers.bind(data.sounds)
	speakers.play("jade_click",100)
	speakers.play("click",0)
	check(loud.call()==0,"chưa có gói âm thì tên mới im, mức 0 thì im")
	# Rỗng là clip dài 0 giây, nên thay bằng clip có tiếng.
	data.sounds.click = data.sounds["jade_click_1.wav"]
	for i in 3:
		speakers.play("click",50)
	check(loud.call()==3 and is_equal_approx(cues.channels.filter(func(player): return player.playing)[0].volume_linear,0.5),"tiếng cũ kêu chồng và theo mức âm")
	silence(cues)
	speakers.bind(data.sounds,data.cues)
	for i in 40:
		var before:int = cues.last.get("jade_click",[0,-1])[1]
		speakers.play("jade_click",100)
		check(cues.last.jade_click[1]!=before,"hai lần liền không dùng cùng một biến thể")
		check(loud.call()<=2,"không quá toi_da tiếng cùng lúc")
	var player:AudioStreamPlayer = cues.channels.filter(func(one): return one.playing)[0]
	check(is_equal_approx(player.volume_db,-6),"độ to theo gain_db")
	check(absf(player.pitch_scale-1)<=0.05,"cao độ lệch trong khoảng lech_cao_do")
	speakers.play("jade_click",250)
	check(cues.channels.all(func(one): return one.volume_db<=0),"mức trên 100 không làm to thêm")
	silence(cues)
	speakers.play("wooden_knock",100)
	silence(cues)
	speakers.play("wooden_knock",100)
	check(loud.call()==0,"hai tiếng cùng tên cách nhau ít nhất cach_ms")
	speakers.play("khong_co",100)
	check(loud.call()==0,"tên lạ thì im")
	check(speakers.get_child_count()+cues.get_child_count()==nodes,"phát tiếng không tạo node")
	speakers.free()

func silence(cues):
	for i in cues.CHANNELS:
		cues.channels[i].stop()
		cues.ends[i] = 0

# client_app.gd chuyển tên âm, nhịp rung và hai cài đặt.
func check_route():
	var client := Client.new()
	for part in [client.infra,client.ui]:
		client.remove_child(part)
		part.free()
	var infra := InfraFakes.FakeInfra.new()
	var ui := UiFakes.FakeUi.new()
	client.infra = infra
	client.ui = ui
	infra.machine = Machine.new()
	infra.machine.feel = [false,true]
	client._ready()
	check(not ui.hands.vibration and ui.hands.calm,"ui nhận hai cài đặt trước khung đầu")
	client.route("save_feel",{"vibration":true,"calm":false})
	check(infra.machine.feel==[true,false] and infra.link.sent.is_empty(),"save_feel ghi trên máy, không gửi server")
	ui.feel(true,false)
	client.volume = [100,40]
	ui.hands.sounds = PackedStringArray(["jade_click","wooden_knock"])
	ui.hands.buzz = 12
	client.respond()
	client.online = true
	ui.hands.sounds = PackedStringArray(["paper_touch"])
	client.respond()
	check(infra.speaker.played==[["jade_click",100],["wooden_knock",100],["paper_touch",40]],"âm theo thứ tự, trong game thì theo thanh Âm hiệu: %s"%[infra.speaker.played])
	check(infra.machine.buzzed==[12],"rung một lần, 0 thì không gọi máy")
	infra.free()
	ui.free()
	client.free()

func check_feel():
	var services := Services.new()
	var device := Device.new(services)
	device.feel_path = base.path_join("feel.cfg")
	var read := func():
		var launch = device.launch()
		return [launch.vibration,launch.calm]
	check(read.call()==[true,false],"chưa lưu thì bật rung, không giảm chuyển động")
	device.save_feel(false,true)
	check(read.call()==[false,true],"lần mở sau đọc lại đúng")
	FileAccess.open(device.feel_path,FileAccess.WRITE).store_string("[feel]\nvibration=\"tat\"\ncalm=true\n")
	check(read.call()==[true,true],"giá trị sai kiểu về mặc định")
	FileAccess.open(device.feel_path,FileAccess.WRITE).store_string("")
	check(read.call()==[true,false],"file rỗng về mặc định")
	device.feel_path = base.path_join("khong/co/feel.cfg")
	device.save_feel(false,true)
	check(read.call()==[true,false],"máy không ghi được thì bỏ qua")
	for part in [services.gateway,services.library,services.speakers,services.recorder]:
		part.free()
	services.free()
	# ui giữ nhịp rung, tắt rung thì bỏ.
	var ui = load("res://src/ui/ui.gd").new()
	root.add_child(ui)
	ui.state.view.clicks.buzz = 12
	check(ui.actions().take_vibration()==12 and ui.actions().take_vibration()==0,"mỗi nhịp rung lấy một lần")
	ui.feel(false,true)
	ui.state.view.clicks.buzz = 12
	check(ui.actions().take_vibration()==0 and ui.state.calm,"tắt rung thì không báo rung")
	ui.feel(true,false)
	check(ui.actions().take_vibration()==0,"nhịp bỏ lúc tắt không dồn lại")
	# Người chơi đổi trong Thiết Lập: hiệu lực ngay, báo lên để ghi trên máy, 15 số gửi server giữ nguyên.
	var settings = ui.state.view.settings
	var numbers := [100,40,300,0,1,0,0,1,0,0,0,0,1,0,2]
	settings.show()
	settings.open(numbers)
	check(settings.feels.vibration.button_pressed and not settings.feels.calm.button_pressed,"mở Thiết Lập thấy đúng hai cài đặt đang dùng")
	settings.feels.vibration.button_pressed = false
	settings.feels.calm.button_pressed = true
	ui.state.view.clicks.buzz = 12
	check(ui.actions().take_vibration()==0 and ui.state.view.clicks.table.chung.giam_chuyen_dong,"đổi nút có hiệu lực ngay")
	settings.finish(true)
	var sent := []
	for intent in ui.actions().drain():
		sent.append([intent.op,intent.data])
	check(sent==[["save_feel",{"vibration":false,"calm":false}],["save_feel",{"vibration":false,"calm":true}],["save_settings",{"values":numbers}]],
		"thao tác từ Thiết Lập: %s"%[sent])
	ui.free()

func measure(path:String):
	var start := Time.get_ticks_usec()
	var rows := Kit.read({"am":path})
	var middle := Time.get_ticks_usec()
	var library := Library.new()
	library.packs.assets = {"sounds":{},"visuals":{"kit":rows}}
	var data := library.take()
	library.free()
	print("MEASURE luồng nền %.2f ms, luồng chính %.2f ms, %d clip"%[(middle-start)/1000.0,(Time.get_ticks_usec()-middle)/1000.0,data.sounds.size()])
	check(data.cues.size()==Actions.SOUNDS.size()-1 and Actions.SOUNDS.slice(1).all(data.cues.has),"gói thật có đủ mọi tên trong SOUNDS")
