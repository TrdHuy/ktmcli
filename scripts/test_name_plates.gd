extends SceneTree
# Nhãn trên đầu kiểu mới (KiemTheMobile#335): mặc định tắt và không động tới nhãn cũ, gói thiếu hay hỏng thì nhãn cũ còn nguyên,
# bật thì đủ dữ liệu của nhãn cũ. Không cần hình game. --packs=<folder> thêm phần chạy với nhan-ten.zip và font.zip thật.
const View = preload("res://src/ui/view.gd")
const Plates = preload("res://src/ui/name_plates.gd")
const Pack = preload("res://src/infra/content/interface_kit.gd")
const Kit = preload("res://src/ui/kit.gd")
const KHUNG := "shader_type canvas_item;\nvoid fragment(){}\n"
var failures := 0
var base := OS.get_user_data_dir().path_join("name-plates")
var packs := ""

# Bản headless không có khung hình nào được vẽ, nên bước vẽ thử không bao giờ xong. Ở đây không đợi bước đó.
class Painted extends "res://src/ui/name_plates.gd":
	func warm(next:Control,files:Dictionary):
		next.nap_hieu_ung(files)

func _initialize():
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--packs="):
			packs = argument.trim_prefix("--packs=")
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		push_error("FAIL "+text)

func pack(name:String,files:Dictionary) -> String:
	var path := base+"/"+name+".zip"
	DirAccess.remove_absolute(path)
	var zip := ZIPPacker.new()
	zip.open(path)
	for file in files:
		zip.start_file(file)
		zip.write_file(files[file])
		zip.close_file()
	zip.close()
	return path

func spec() -> Dictionary:
	var frames := {}
	for name in Plates.FRAMES+["co_bang","doi_truong","doi_vien","pk","tinh_anh","boss","he_1","he_2"]:
		frames[name] = {"o":[0,0,60,40],"le":2,"trai":10,"phai":10,"chu":[8,8],"tam":18,"cao":36,"lan":[2,2,2,30],"chin":12}
	return {"khung":frames,"kieu":{"lon":["ten",31],"nho":["phu",23],"qh":["quan",34]},"mau":{},"rong_thanh":{},
		"muc":{"vo_song":{"sang":"#ffd257","quet":0.0,"giay":4,"tho":0.0,"tren":"#fff6cf","duoi":"#ffd257","vien":"#1a100a"}},
		"bac":{"tai_phu":[{"moc":600,"ten":"Siêu Phàm","muc":"sieu_pham"},{"moc":300000,"ten":"Vô Song","muc":"vo_song"}],
			"quan_ham":[{"moc":1,"ten":"Trí Sự","muc":"tri_su"}],"danh_hieu":[{"tu":100,"den":111,"khung":"dh_ca_nhan","muc":"vo_song"}]}}

func files() -> Dictionary:
	var picture := Image.create_empty(64,48,false,Image.FORMAT_RGBA8)
	picture.fill(Color.GRAY)
	return {"ui.json":JSON.stringify({"schema":Pack.SCHEMA,"mon":{}}).to_utf8_buffer(),"nhan.png":picture.save_png_to_buffer(),
		"nhan.json":JSON.stringify(spec()).to_utf8_buffer(),"nhan-khung.gdshader":KHUNG.to_utf8_buffer(),"nhan-chu.gdshader":KHUNG.to_utf8_buffer(),
		"hieu-ung.json":"{\"phien_ban\":1}".to_utf8_buffer()}

func groups(change:={},fonts:=["NhanVat","BangHoi","Title","Text"]) -> Dictionary:
	var row := files().merged(change,true)
	for name in change:
		if change[name]==null:
			row.erase(name)
	var letters := {}
	for name in fonts:
		letters["ChiTangBong-%s.ttf"%name] = ThemeDB.fallback_font.data
	return Pack.read({"nhan-ten":pack("nhan-ten",row),"font":pack("font",letters)})

func prepare(data:Dictionary) -> Array:
	var plates = Painted.new()
	var answer := []
	plates.settled.connect(func(fault): answer.append(fault))
	root.add_child(plates)
	plates.prepare(Kit.new(data))
	var limit := Time.get_ticks_msec()+20000
	while not answer and Time.get_ticks_msec()<limit:
		await process_frame
	check(answer.size()==1,"nạp gói phải trả lời đúng một lần")
	return [plates,answer[0] if answer else ""]

func role(id:int,extra:={}) -> Dictionary:
	return {"id":id,"leader":false,"mounted":false,"point":Vector2(400,330),"bubble":Vector2(400,280),"name":"Lam","color":Color.WHITE,"hp":75,
		"hp_color":Color.GREEN,"mp":-1,"team":"","pk":"","title":"","guild":"","personal":"","mantle":{},"office":{}}.merged(extra,true)

func loading(view):
	view.show_session({"phase":"loading_region","riding":false,"role":1,"name":"Lam","enabled":true,"failure":"","choices":[],"servers":[],"recent":-1,"options":[]})

# Tắt: đúng cây node cũ, nhãn cũ hiện, không giải nén gì. Bật mà gói hỏng: nút tự tắt, nhãn cũ còn nguyên.
func check_switch():
	check(Plates.PACK in Pack.EXTRAS,"gói nhãn phải được tải")
	root.size = Vector2i(1280,720)
	var view = View.new()
	root.add_child(view)
	await process_frame
	check(not view.settings.plates.button_pressed and view.plates==null,"nhãn mới phải tắt sẵn")
	view.pictures = Kit.new(groups())
	check(view.pictures.made.is_empty() and view.headers.visible and view.role_headers.visible,"tắt thì nhãn cũ vẽ như trước")
	loading(view)
	check(view.plates==null,"nút tắt mà vẫn nạp ở màn chờ")
	view.settings.show_shortcuts(true,true,false)
	check(not view.settings.plates.visible,"người chơi thường không thấy nút thử")
	view.settings.show_shortcuts(true,true,true)
	check(view.settings.plates.visible,"người thử phải thấy nút")
	var children:int = view.layers.underlay.get_child_count()
	view.pictures = Kit.new(groups({"nhan.json":null}))
	view.settings.plates.button_pressed = true
	check(view.plates==null and view.headers.visible,"đang ở trong map thì chưa được nạp")
	loading(view)
	await process_frame
	await process_frame
	check(view.plates==null and not view.settings.plates.button_pressed and view.headers.visible and view.role_headers.visible,"gói thiếu thì nhãn cũ còn nguyên")
	check("lỗi" in view.settings.plates.text,"nút phải báo lỗi")
	check(view.layers.underlay.get_child_count()==children,"tắt rồi mà còn node thừa")
	# Bật thật, rồi tắt khi đang chạy và khi đang nạp dở.
	view.plates = null
	view.judge_plates("")
	check(not view.headers.visible and not view.role_headers.visible,"nạp xong thì nhãn cũ nhường chỗ")
	view.switch_plates(false)
	view.show_headers(true)
	view.pictures = Kit.new(groups())
	view.settings.plates.button_pressed = true
	loading(view)
	check(view.plates and view.plates.loading and view.headers.visible,"đang nạp thì nhãn cũ vẫn hiện")
	view.settings.plates.button_pressed = false
	for i in 60:
		await process_frame
	check(view.plates==null and view.headers.visible and view.layers.underlay.get_child_count()==children,"tắt khi đang nạp dở phải về như cũ")
	view.free()

func check_faults():
	for row in [[{"nhan.json":null},"thiếu nhan.json"],[{"nhan.json":"hỏng".to_utf8_buffer()},"nhan.json hỏng"],[{"nhan.json":"{\"khung\":[]}".to_utf8_buffer()},"nhan.json hỏng"],
			[{"nhan.png":"hỏng".to_utf8_buffer()},"nhan.png hỏng"],[{"nhan-chu.gdshader":"shader_type canvas_item;\nvoid fragment(){ sai }".to_utf8_buffer()},"shader không biên dịch được"]]:
		var got := await prepare(groups(row[0]))
		check(got[1]==row[1] and got[0].layer==null,"%s mà trả lời: %s"%[row[1],got[1]])
		got[0].free()
	var old_font := await prepare(groups({},["Title","Text"]))
	check(old_font[1]=="thiếu font","gói font cũ")
	old_font[0].free()
	var nothing := await prepare({})
	check(nothing[1]!="" and nothing[0].layer==null,"chưa có gói")
	nothing[0].free()
	var broken := await prepare(groups({"hieu-ung.json":"{}".to_utf8_buffer()}))
	check(broken[1]!="" and broken[0].layer==null,"hiệu ứng hỏng thì không bật một nửa")
	broken[0].free()

func check_rows():
	var got := await prepare(groups())
	var plates = got[0]
	check(got[1]=="" and plates.layer!=null,"gói đủ mà không bật được: "+got[1])
	if not plates.layer:
		return
	var roles := {"rows":[role(5,{"leader":true,"mp":40,"guild":"[Bang hội] Hoa Sơn","personal":"Tân nhân vương","team":"Icon_Doitruong","pk":"PK 3","mantle":{"RoleValue":300000},"office":{"ID":1}}),
		role(6,{"name":"<color=#ff0000>Hồng</color>"})],"bubbles":{5:{"text":"đi thôi","ready":true,"alpha":0.5},6:{"text":"chờ","ready":false,"alpha":1.0}}}
	var unit := {1:601,4:2,5:35,17:3}
	var units := {"rows":[{"id":"a","point":Vector2(100,300),"bar":true,"boss":true,"percent":60,"name":"Bạch Hổ Vương","title":"","icon":plates,"owner":unit},
		{"id":"b","point":Vector2(200,300),"bar":true,"boss":true,"percent":60,"name":"Cường Tặc","title":"","icon":null,"owner":{1:602,4:1,5:20,17:2}},
		{"id":"c","point":Vector2(300,300),"bar":true,"boss":false,"percent":50,"name":"","title":"","icon":null,"owner":{1:603,4:1,5:20,17:0}},
		{"id":"d","point":Vector2(500,300),"bar":false,"boss":false,"percent":0,"name":"Phú Thương","title":"Thương Nhân","icon":null,"owner":null},
		{"id":"e","point":Vector2(600,300),"bar":false,"boss":false,"percent":0,"name":"","title":"x","icon":null,"owner":null}]}
	plates.refresh(true,roles,units,func(id): return 100 if id==5 else -1,6,601)
	var me:Dictionary = plates.rows[0][0]
	var peer:Dictionary = plates.rows[0][1]
	check(me.tai_phu.chu=="Vô Song" and me.quan_ham.chu=="Trí Sự" and me.danh_hieu.muc=="vo_song","bậc tài phú, quan hàm, danh hiệu: %s"%me)
	check(me.doi=="truong" and me.pk==3 and me.guild=="[Bang hội] Hoa Sơn" and me.chat=="đi thôi" and me.chat_mo==0.5 and me.uu_tien==2,"nhãn của mình: %s"%me)
	check(peer.name=="Hồng" and peer.color==Color.RED and not peer.has("chat") and not peer.has("tai_phu") and peer.uu_tien==1,"nhãn người khác: %s"%peer)
	var mobs:Array = plates.rows[1]
	check(mobs.size()==4 and mobs[0].bac=="boss" and mobs[0].cap==35 and mobs[0].he==2 and mobs[0].uu_tien==1 and mobs[1].bac=="tinh_anh" and mobs[1].he==0,"quái: %s"%[mobs])
	check(not mobs[2].has("bac") and not mobs[2].has("cap") and mobs[3].title=="Thương Nhân","quái thường và NPC: %s"%[mobs])
	check(plates.layer.song.size()==7,"số nhãn đang vẽ: %d"%plates.layer.song.size())
	check(not plates.layer.song.qc.o.has("vien_lon"),"tắt tên quái thì chỉ còn thanh máu")
	var before:Array = plates.rows
	plates.refresh(false,roles,units,func(_id): return -1,6,601)
	check(is_same(before,plates.rows),"cảnh đứng yên mà vẫn dựng lại hàng")
	plates.refresh(true,{"rows":[],"bubbles":{}},{"rows":[]},func(_id): return -1,0,0)
	check(plates.layer.song.is_empty(),"rời map phải hết nhãn")
	plates.free()

func check_real():
	var data:Dictionary = Pack.read({"nhan-ten":packs+"/nhan-ten.zip","font":packs+"/font.zip"})
	var got := await prepare(data)
	check(got[1]=="" and got[0].layer!=null,"gói thật: "+got[1])
	if got[0].layer:
		var layer = got[0].layer
		check(layer.co_shader and layer.hieu.vat_lieu.size()>1,"shader của gói thật")
		for value in [600,1000,1500,3000,6000,12000,24000,60000,120000,300000]:
			check(layer.bac_cua("tai_phu",value).get("chu","")!="","tài phú %d"%value)
		for rank in range(1,9):
			check(layer.bac_cua("quan_ham",rank).get("chu","")!="","quan hàm %d"%rank)
	got[0].free()

func run():
	DirAccess.make_dir_recursive_absolute(base)
	await check_faults()
	await check_rows()
	await check_switch()
	if packs:
		await check_real()
	else:
		print("SKIP gói thật: không có --packs")
	if failures:
		print("%d lỗi"%failures)
	else:
		print("PASS name plates: tắt sẵn, gói thiếu hoặc hỏng, dữ liệu từng nhãn, tắt giữa chừng")
	quit(int(failures>0))
