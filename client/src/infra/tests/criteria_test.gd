extends RefCounted

# Tiêu chí xong của infra ở đợt 3. Không cần server hay gói nội dung.
const Infra = preload("../module.gd")
var door:Script = preload("../module.gd")
var problems := []

func check(ok:bool,text:String):
	if not ok:
		problems.append(text)

func command(op:String,data:={}) -> Infra.Command:
	var result := Infra.Command.new()
	result.op = op
	result.data = data
	return result

func run(root:Node):
	var infra:Infra.Infra = door.call("make")
	root.add_child(infra)
	var link := infra.connection()
	check(link==infra.connection() and infra.content()==infra.content(),"mỗi phần là một đối tượng suốt đời infra")
	var frame := link.poll(0)
	check(frame.phase=="guest" and frame.update.phase=="idle","mới mở: guest, chưa tải gì")
	check(frame.link.failure.is_empty() and frame.hero.goods==null,"chưa đăng nhập thì chưa có dữ liệu nhân vật")
	link.send(command("mount"))
	check(link.poll(0).phase=="guest","lệnh trong game bị bỏ qua khi chưa vào game")
	var select := await link.enter(command("select",{"index":0}))
	check(select=="guest","chọn nhân vật ở phase guest không làm gì")
	check(infra.device().launch().platform==OS.get_name(),"Launch.platform là tên hệ điều hành")
	check(infra.device().margin(1280.0)==0.0 or OS.has_feature("mobile"),"chỉ điện thoại có lề tai thỏ")
	check(infra.content().tiles(Infra.Tiles.new()).is_empty(),"chưa mở map thì không có ảnh nền")
	check(infra.content().failed_pack()==0,"chưa tải thì không có gói lỗi")
	var rolls := Infra.Job.new()
	rolls.kind = Infra.Job.Kind.ROLLS
	rolls.request = {"rows":[]}
	check((await infra.content().load_job(rolls)).is_empty(),"không có món thì không có chỉ số ngẫu nhiên")
	# Chế độ khán giả (#237): không còn đường gửi nào. Route sai nên không mở kết nối nào.
	link.watch("/kiem-thu","")
	frame = link.poll(0)
	check(frame.watch.active,"watch() bật Frame.watch.active")
	var phase := frame.phase
	check(await link.enter(command("login",{"user":"a","password":"b","remember":true}))==phase,"đang xem bot thì không đăng nhập")
	check((await link.account("register",{})).is_empty(),"đang xem bot thì không gọi SDK")
	infra.queue_free()
	return problems
