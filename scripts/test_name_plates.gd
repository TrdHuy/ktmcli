extends SceneTree
# Nhãn trên đầu kiểu mới (KiemTheMobile#335): bật sẵn, nạp trong màn chờ vào map đầu tiên, gói thiếu, hỏng hay nạp quá lâu
# thì nhãn cũ còn nguyên, và nhãn mới đủ dữ liệu của nhãn cũ. Không cần hình game. --packs=<folder> thêm phần chạy với nhan-ten.zip và font.zip thật.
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

func loading(view,phase:="loading_region"):
	view.show_session({"phase":phase,"riding":false,"role":1,"name":"Lam","enabled":true,"failure":"","choices":[],"servers":[],"recent":-1,"options":[]})

# Vào map lần đầu thì nạp một lần, rồi giữ qua đổi map, đăng xuất, đổi nhân vật và mất kết nối.
func check_session():
	var view = View.new()
	root.add_child(view)
	await process_frame
	view.pictures = Kit.new(groups())
	loading(view)
	check(view.plates!=null and view.plates.loading and view.headers.visible,"màn chờ đầu tiên phải nạp mà không ai bấm nút")
	check(view.awaiting_plates(1000),"màn chờ phải đợi nhãn đang nạp")
	view.plates.stopped = true                               # bản headless không vẽ, nên không cho nạp nốt
	while view.plates.loading:
		await process_frame
	await process_frame
	view.plates = Painted.new()
	view.layers.underlay.add_child(view.plates)
	view.plates.settled.connect(view.judge_plates)
	view.plates.prepare(view.pictures)
	while view.plates.loading:
		await process_frame
	var kept = view.plates
	check(kept.layer!=null and not view.awaiting_plates(2000) and not view.headers.visible,"nạp xong thì vào game bằng nhãn mới")
	for phase in ["playing","loading_region","playing","reconnecting","playing","lost","guest","servers","roster","entering","loading_region","playing"]:
		loading(view,phase)
		check(view.plates==kept and not kept.loading and not view.headers.visible and not view.role_headers.visible,"qua %s phải giữ nguyên nhãn mới"%phase)
	kept.refresh(true,{"rows":[role(5,{"leader":true})],"bubbles":{}},{"rows":[]},func(_id): return -1,0,0)
	check(kept.layer.song.has("v5"),"nhân vật đầu phải có nhãn")
	kept.refresh(true,{"rows":[role(9,{"leader":true})],"bubbles":{}},{"rows":[]},func(_id): return -1,0,0)
	check(kept.layer.song.keys()==["v9"],"đổi nhân vật mà còn nhãn của nhân vật trước")
	view.free()

# Nạp mãi không xong: đợi tới hạn rồi vào game bằng nhãn cũ, và không thử lại ở map sau.
func check_patience():
	var view = View.new()
	root.add_child(view)
	await process_frame
	view.pictures = Kit.new(groups())
	loading(view)
	var stuck = view.plates
	var now := 1000
	var frames := 0
	while view.awaiting_plates(now) and frames<1000:
		now += 100
		frames += 1
	check(absi(frames*100-Plates.PATIENCE)<=200,"màn chờ đợi %d ms"%(frames*100))
	check(view.plates==null and view.headers.visible and view.role_headers.visible and "lỗi" in view.settings.plates.text,"quá hạn phải về nhãn cũ")
	loading(view)
	check(view.plates==null and not view.awaiting_plates(now),"map sau không được đợi lại")
	while is_instance_valid(stuck) and frames<1200:
		frames += 1
		await process_frame
	check(not is_instance_valid(stuck),"bản nạp quá hạn phải tự xóa")
	var paused := Painted.new()
	paused.loading = true
	check(not paused.expired(1000) and not paused.expired(3600000),"app vừa ở nền ra thì chưa hết hạn")
	paused.free()
	view.free()

# Tắt: đúng cây node cũ, nhãn cũ hiện, không giải nén gì. Bật mà gói hỏng: nút tự tắt, nhãn cũ còn nguyên.
func check_switch():
	check(Plates.PACK in Pack.EXTRAS,"gói nhãn phải được tải")
	root.size = Vector2i(1280,720)
	var view = View.new()
	root.add_child(view)
	await process_frame
	check(view.settings.plates.button_pressed and view.plates==null,"nhãn mới phải bật sẵn và chưa nạp ở màn đăng nhập")
	view.settings.plates.button_pressed = false
	view.pictures = Kit.new(groups())
	check(view.pictures.made.is_empty() and view.headers.visible and view.role_headers.visible,"tắt thì nhãn cũ vẽ như trước")
	loading(view)
	check(view.plates==null,"nút tắt mà vẫn nạp ở màn chờ")
	view.settings.show_shortcuts(true,true,false)
	check(not view.settings.plates.visible,"người chơi thường không thấy nút thử")
	view.settings.show_shortcuts(true,true,true)
	check(view.settings.plates.visible,"người thử phải thấy nút")
	view.settings.note_plates("một trạng thái dài hơn hẳn nút")
	check(view.settings.plates.get_minimum_size().x<242,"chữ dài làm nút nở ra")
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
	var fading = view.plates
	view.settings.plates.button_pressed = false
	var limit := Time.get_ticks_msec()+20000
	while is_instance_valid(fading) and Time.get_ticks_msec()<limit:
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

func tap(at:Vector2):
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event)

# Biển bày bán và tên đồ rơi: nhãn mới vẽ, bấm và chờ hiện vẫn như cũ.
func check_signs():
	var view = View.new()
	root.add_child(view)
	await process_frame
	view.show()
	view.layers.underlay.show()
	for child in view.layers.get_children():                 # chỉ thử biển, không để bảng khác nhận bấm
		child.visible = child==view.layers.underlay
	var signs = view.stall_labels
	view.pictures = Kit.new(groups())
	view.plates = Painted.new()
	view.layers.underlay.add_child(view.plates)
	view.plates.settled.connect(view.judge_plates)
	var people := [role(1,{"leader":true,"point":Vector2(200,400)}),role(2,{"point":Vector2(600,410)}),role(3,{"point":Vector2(620,400)}),role(4,{"point":Vector2(1000,400)})]
	var long := "Tiệm Của Một Người Có Cái Tên Rất Là Dài Không Đọc Hết"
	var vendors := {2:"Bán Đồ Cấp 10",3:"Thu Mua",4:long}
	var roles := {"rows":people,"bubbles":{}}
	var loot := [{"id":2,"title":"Huyền Tinh","color":Color("ff8e3d"),"header":Vector2(300,600)},{"id":7,"title":"Áo Vải","color":Color("78ff1f"),"header":Vector2(500,600)},
		{"id":8,"title":"","color":Color.WHITE,"header":Vector2(700,600)},{"id":9,"title":"Kim Sang Dược","color":Color("ffffff"),"header":Vector2(900,600)}]
	var draw := func(now:int):
		signs.update_rows(people,vendors,"Hàng Tốt",1.0,1,now)
		view.hud.drops.visible = view.plates.refresh(true,roles,{"rows":[]},func(_id): return -1,0,0,signs,loot)
	draw.call(0)
	draw.call(100)
	draw.call(1000)
	var old:Rect2 = signs.active[2].sign.get_global_rect()
	check(signs.active[2].sign.self_modulate.a==1.0 and view.hud.drops.visible,"chưa nạp xong thì biển và tên đồ rơi cũ vẽ")
	tap(old.position+Vector2(5,5))
	check(signs.take()==2,"biển cũ phải bấm được")
	view.plates.prepare(view.pictures)
	while view.plates.loading:
		await process_frame
	signs.update_rows([],{},"",1.0,1,1500)
	draw.call(2000)
	check(not view.plates.layer.song.has("kb2"),"biển hiện trước khi hết chờ")
	draw.call(2100)
	var song:Dictionary = view.plates.layer.song
	check(song.has("kb2") and song.has("kb3") and song.has("kb4") and not song.has("kb1"),"biển người khác chờ 100 ms, biển mình chờ 1 giây")
	draw.call(3000)
	check(song.has("kb1") and signs.active[1].sign.self_modulate.a==0.0 and not view.hud.drops.visible,"nhãn mới vẽ thì bản cũ phải ẩn")
	for id in [1,2,3,4]:
		var drawn:Rect2 = view.plates.layer.vung("kb%d"%id)
		var hit:Rect2 = signs.active[id].sign.get_global_rect()
		check(drawn.has_area() and hit.position.distance_to(drawn.position)<1 and hit.size.distance_to(drawn.size)<1,"vùng bấm %s khác hình %s"%[hit,drawn])
	check(song.kb4.nd[1].ends_with("…") and view.plates.layer.do_chu("nho",song.kb4.nd[1])<=300*view.plates.layer.ty and song.kb2.nd[1]=="Bán Đồ Cấp 10","tên dài phải cắt, tên ngắn giữ nguyên")
	var middle:Vector2 = view.plates.layer.vung("kb2").intersection(view.plates.layer.vung("kb3")).get_center()
	tap(middle)
	check(signs.take()==2,"hai biển đè nhau thì bấm trúng biển nằm trên")
	tap(view.plates.layer.vung("kb4").get_center())
	check(signs.take()==4,"bấm biển mới")
	tap(view.plates.layer.vung("kb1").get_center())
	check(signs.take()==0,"biển của mình không mở gì")
	signs.active[4].sign.custom_minimum_size = Vector2(40,20)  # khung của bộ hình mới có lề, nên nút không thu về 0 được
	song.kb4.mo = 0.0
	signs.settle(view.plates.places(signs.shown()))
	tap(view.plates.layer.vung("kb4").get_center())
	check(signs.take()==0,"biển bị che hẳn thì không bấm trúng")
	tap(signs.active[4].sign.get_global_rect().position+Vector2(2,2))
	check(signs.take()==0,"nút của biển bị che không được nhận bấm ở góc màn hình")
	signs.active[4].sign.custom_minimum_size = Vector2.ZERO
	song.kb4.mo = 1.0
	check(song.kr2.nd==["roi","Huyền Tinh",Color("ff8e3d"),true] and song.kr7.nd[3]==false and song.kr9.nd==["roi","Kim Sang Dược",Color("ffffff"),false] and not song.has("kr8"),"tên đồ rơi, màu và khung")
	check(song.kr2.goc==Vector2(300,600) and song.kr2.uu_tien<song.v2.uu_tien and song.kr7.uu_tien<song.kr2.uu_tien and song.kb1.uu_tien>song.v1.uu_tien and song.kb2.uu_tien>song.v2.uu_tien and song.kb2.uu_tien<=1,"chỗ đặt và thứ tự")
	var heap := range(Plates.HEAP+1).map(func(i): return {"id":100+i,"title":"Vải","color":Color.WHITE,"header":Vector2(i*10,600)})
	check(view.plates.refresh(true,roles,{"rows":[]},func(_id): return -1,0,0,signs,heap) and not song.has("kr100"),"quá đông đồ rơi thì để bản cũ vẽ")
	check(not view.plates.refresh(true,roles,{"rows":[]},func(_id): return -1,0,0,signs,heap.slice(1)) and song.has("kr101"),"đủ chỗ thì nhãn mới vẽ lại")
	vendors.erase(2)
	loot.pop_front()
	draw.call(3100)
	check(not song.has("kb2") and not song.has("kr2") and not signs.active.has(2),"dọn hàng, nhặt đồ thì hết nhãn")
	view.settings.plates.button_pressed = false
	draw.call(3200) if view.plates else signs.update_rows(people,vendors,"Hàng Tốt",1.0,1,3200)
	check(signs.active[3].sign.self_modulate.a==1.0 and signs.active[3].sign.size.is_equal_approx(signs.SIGN) and view.hud.drops.visible,"tắt nhãn mới thì biển cũ trở lại")
	tap(signs.active[4].sign.get_global_rect().get_center())
	check(signs.take()==4,"tắt rồi vẫn bấm được biển")
	view.free()

# Khung thanh hai đầu nhọn: ruột phải theo hình lòng khung ở cả hai đầu, không đè lên viền vàng (KiemTheMobile#425).
func check_fill():
	var gold := Color("e0b04a")
	var picture := Image.create_empty(512,64,false,Image.FORMAT_RGBA8)
	for y in 40:
		for x in 64:
			var edge := minf(minf(x,63-x)-absf(y-19.5)+20-9,minf(y,39-y))     # khoảng cách tới mép khung, âm là ngoài khung
			if edge>=0:
				picture.set_pixel(x,y,gold if edge<5 else Color("101116"))
	picture.fill_rect(Rect2i(70,0,16,16),Color.WHITE)
	picture.fill_rect(Rect2i(90,0,16,16),Color(1,1,1,0.5))
	var table := spec()
	for name in ["thanh_hp","thanh_mp","thanh_boss"]:
		table.khung[name] = {"o":[0,0,64,40],"le":0,"trai":26,"phai":26,"chu":[0,0],"tam":20,"cao":20,"lan":[14,6,14,34]}
	table.khung.ruot = {"o":[70,0,16,16],"le":0}
	table.khung.bong = {"o":[90,0,16,16],"le":0}
	var got := await prepare(groups({"nhan.png":picture.save_png_to_buffer(),"nhan.json":JSON.stringify(table).to_utf8_buffer()}))
	var plates = got[0]
	plates.refresh(true,{"rows":[role(1,{"hp":100,"mp":40})],"bubbles":{}},{"rows":[]},func(_id): return -1,0,0)
	var bars:Array = plates.layer.song.v1.thanh
	check(bars.size()==2 and bars.all(func(bar): return bar.size()>2 and bar[2]),"ruột thanh phải cắt theo lòng khung")
	if bars[0].size()>2 and bars[0][2]:
		var sheet:Image = plates.layer.hinh.get_image()
		for look in bars[0][2][0]:
			var covered := 0
			var missed := 0
			for y in 40:
				for x in 64:
					var hollow:bool = picture.get_pixel(x,y).a>0 and picture.get_pixel(x,y).v<0.3
					var drawn:float = sheet.get_pixel(look.o[0]+x,look.o[1]+y).a if Rect2(look.manh[0][0],look.manh[0][1],look.manh[0][2],look.manh[0][3]).has_point(Vector2(x+0.5,y+0.5)) else 0.0
					check(hollow or drawn==0,"ruột đè lên viền ở %d,%d"%[x,y])
					covered += int(hollow and drawn>0)
					missed += int(hollow and drawn==0)
			check(covered>missed*5,"ruột bỏ trống lòng khung: %d điểm có, %d điểm không"%[covered,missed])
		var frame:Rect2 = bars[0][2][1]
		var inside:Rect2 = bars[0][0]
		check(is_equal_approx(inside.position.x-frame.position.x,frame.end.x-inside.end.x) and inside.position.x-frame.position.x<8*plates.layer.ty,"ruột phải tới sát hai mũi nhọn")
	plates.free()

func check_real():
	var data:Dictionary = Pack.read({"nhan-ten":packs+"/nhan-ten.zip","font":packs+"/font.zip"})
	var got := await prepare(data)
	check(got[1]=="" and got[0].layer!=null,"gói thật: "+got[1])
	if got[0].layer:
		var layer = got[0].layer
		for name in ["thanh_hp","thanh_mp","thanh_boss"]:
			check(layer.bang.khung[name].has("duc"),"gói thật: không tìm được lòng của "+name)
		check(layer.co_shader and layer.hieu.vat_lieu.size()>1,"shader của gói thật")
		for value in [600,1000,1500,3000,6000,12000,24000,60000,120000,300000]:
			check(layer.bac_cua("tai_phu",value).get("chu","")!="","tài phú %d"%value)
		for rank in range(1,9):
			check(layer.bac_cua("quan_ham",rank).get("chu","")!="","quan hàm %d"%rank)
		# Gói có mức gọn: đông người có quan hàm thì bản thân và 8 người gần nhất giữ hiệu ứng đủ. Gói cũ thì ai cũng đủ.
		var crowd := range(20).map(func(i): return role(i+1,{"leader":i==0,"point":Vector2(100+i*400,400),"office":{"ID":8}}))
		got[0].refresh(true,{"rows":crowd,"bubbles":{}},{"rows":[]},func(_id): return -1,0,0)
		var small:Array = crowd.filter(func(row): return layer.song["v%d"%row.id].get("gon",false)).map(func(row): return row.id)
		var light:bool = layer.hieu.co(layer.bac_cua("quan_ham",8).muc,"gon")
		print("gói thật có mức gọn: ",light)
		check(small==(range(10,21) if light else []),"người dùng mức gọn: %s"%[small])
	got[0].free()

func run():
	# Bản headless không vẽ. Luồng nền đọc xong thật sớm thì lớp thật đã sang bước vẽ thử, nên phải báo "đã vẽ" thay.
	process_frame.connect(func(): RenderingServer.frame_post_draw.emit())
	Engine.max_fps = 200                                     # chờ luồng nền theo thời gian, đừng đốt hết số khung của --quit-after
	DirAccess.make_dir_recursive_absolute(base)
	await check_faults()
	await check_rows()
	await check_switch()
	await check_session()
	await check_patience()
	await check_signs()
	await check_fill()
	if packs:
		await check_real()
	else:
		print("SKIP gói thật: không có --packs")
	if failures:
		print("%d lỗi"%failures)
	else:
		print("PASS name plates: bật sẵn, hạn chờ, đăng nhập lại, gói thiếu hoặc hỏng, dữ liệu từng nhãn, tắt giữa chừng, biển bày bán, đồ rơi")
	quit(int(failures>0))
