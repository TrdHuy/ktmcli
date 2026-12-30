extends RefCounted

# Tiêu chí xong của content, không cần nguồn nội dung. Đọc gói thật do scripts/test_infra_module.gd và các test content kiểm.
const Content = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

# Phần có contract nhưng chưa cài. KTM_CRITERIA=1 thì báo lỗi, bình thường chỉ ghi ra.
func built(maker:String) -> bool:
	if door.get_script_method_list().any(func(m): return m.name==maker):
		return true
	if OS.get_environment("KTM_CRITERIA")=="1":
		problems.append("module.gd chưa có %s()"%maker)
	else:
		print("CHỜ CÀI ĐẶT ",maker,"()")
	return false

func run(root:Node):
	var library:Content.Library = door.call("make")
	root.add_child(library)
	check(library.status().phase=="idle" and library.version().is_empty(),"chưa kiểm thì phase là idle")
	check(library.peek().is_empty() and library.take().is_empty(),"chưa sẵn sàng thì không có gì để lấy")
	check(not library.answer(true),"không có câu hỏi thì answer() trả false")
	var progress := {}
	check((await library.load_region(35,{},progress)).is_empty() and not library.busy(),"map không có trong bảng thì không đọc, không kẹt busy()")
	check(library.tiles([],[]).is_empty() and library.next_tile()==0 and library.failed_tile()==0,"chưa mở map thì không có ô nào")
	library.clear_tiles()
	library.retire_scene()
	check(not library.reading_scene() and library.failed_pack()==0,"chưa vào cảnh thì không đọc gói nào")
	check((await library.unit_clip("",0,"")).is_empty(),"không có nội dung thì hình rỗng")
	library.cancel_bonus()
	library.release_roster()
	library.release_world()
	library.queue_free()

	var speakers:Content.Speakers = door.call("make_speakers")
	root.add_child(speakers)
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 44100
	clip.data.resize(8)
	speakers.bind({"click":clip})
	check(speakers.has("click") and speakers.clip("click")==clip and speakers.clip("khac")==null,"tìm tiếng theo tên")
	speakers.play("click",0)
	speakers.play("khac",100)
	var request := speakers.begin_login()
	check(request>0 and speakers.begin_login()==0 and speakers.in_login(),"nhạc đăng nhập chỉ mở một lần")
	speakers.change(null)
	speakers.login_ready(request,clip)
	check(not speakers.in_login() and not speakers.playing_map(),"đã vào map thì nhạc đăng nhập tới muộn bị bỏ")
	speakers.sync_units({"quai":{"action":"Hurt","first":true,"clip":clip}},0)
	speakers.sync_units({},0)
	speakers.stop_spells()
	speakers.queue_free()

	var recorder:Content.Recorder = door.call("make_recorder")
	root.add_child(recorder)
	check(not recorder.recording() and not recorder.stop() and recorder.result().is_empty(),"chưa ghi thì không có bản ghi")
	recorder.release()
	recorder.queue_free()

	if built("make_layers"):
		var store:Content.Library = door.call("make")
		root.add_child(store)
		var layers:Content.MapLayers = door.call("make_layers",store)
		check((await layers.open(5)).is_empty(),"không có nội dung thì không có lớp nào, không báo lỗi")
		check(layers.tile_ids().is_empty() and layers.tiles([],[]).is_empty(),"chưa mở gói thì không có ô")
		layers.close()
		layers.close()
		store.queue_free()
	return problems
