extends SceneTree
# Chữ ở các màn trước khi vào game phải đọc rõ trên mọi vùng nền, tối thiểu 4,5:1 (KiemTheMobile#299). Đo bằng màu chữ và
# màu nền ngay sau chữ, với phía sau trắng xóa, đen đặc, và hình nền đăng nhập thật khi có out/http/v2.
# scripts/login_capture.gd đo lại trên ảnh vẽ thật, cần có màn hình.
const View = preload("res://src/ui/view.gd")
const LEAST := 4.5
var failures := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,text:String):
	if not ok:
		failures += 1
		print("FAIL ",text)

static func light(color:Color) -> float:
	var line := color.srgb_to_linear()
	return 0.2126*line.r+0.7152*line.g+0.0722*line.b

static func contrast(a:Color,b:Color) -> float:
	var first := light(a)
	var second := light(b)
	return (maxf(first,second)+0.05)/(minf(first,second)+0.05)

func real_scene() -> Image:
	var zip := ZIPReader.new()
	if zip.open(ProjectSettings.globalize_path("res://").path_join("../out/http/v2/world.zip"))!=OK:
		return null
	var image := Image.new()
	var loaded := image.load_webp_from_buffer(zip.read_file("login_scene.webp")) if zip.file_exists("login_scene.webp") else ERR_FILE_NOT_FOUND
	zip.close()
	return image if loaded==OK else null

# Màu có thể nằm sau ô: hai đầu sáng tối, và từng điểm của hình thật ở đúng chỗ ô đứng.
func behind(node:Control,scene:Image,view:Vector2) -> Array:
	var colors := [Color.WHITE,Color.BLACK]
	if scene:
		var box := node.get_global_rect()
		for y in 12:
			for x in 60:
				var at := (box.position+box.size*Vector2(x+0.5,y+0.5)/Vector2(60,12))/view*Vector2(scene.get_size())
				if Rect2(Vector2.ZERO,scene.get_size()).has_point(at):
					colors.append(scene.get_pixelv(Vector2i(at)))
	return colors

func least(node:Control,style:String,color:Color,scene:Image,view:Vector2) -> float:
	var box := node.get_theme_stylebox(style)
	var cover := Color.TRANSPARENT
	if box is StyleBoxFlat and not (node is Button and node.flat):
		cover = box.bg_color
	elif box is StyleBoxTexture:
		var image:Image = box.texture.get_image()
		cover = image.get_pixelv(image.get_size()/2)
	var worst := INF
	for back in behind(node,scene,view):
		worst = minf(worst,contrast(color,back.blend(cover)))
	return worst

func run():
	var scene := real_scene()
	print("SCENE ",scene.get_size() if scene else "không có gói hình thật, chỉ thử nền trắng và đen")
	for size in [Vector2i(2340,1080),Vector2i(1920,1200),Vector2i(2208,1840)]:
		await screens(size,scene)
	await roster()
	if failures:
		print("FAIL login contrast ",failures)
		quit(1)
		return
	print("PASS login text contrast on every background, shared scene behind the account pages, chosen role and name plate")
	quit()

func screens(size:Vector2i,scene:Image):
	root.size = size
	var view := root.get_visible_rect().size
	var ui := View.new()
	root.add_child(ui)
	ui.startup.hide()
	var sheet := Image.create(1024,816,false,Image.FORMAT_RGBA8)
	# Ô nhập trong bộ hình thật là một lớp trắng mờ.
	sheet.fill(Color(1,1,1,0.55))
	ui.open({"login_controls":ImageTexture.create_from_image(sheet)})
	ui.show_session({"phase":"guest","role":0,"name":"","enabled":true})
	ui.form.offer_remember(true)
	ui.layout(view)
	await process_frame
	var form = ui.form.form
	var access = ui.access
	for field in [form.user,form.password]:
		check_field(field,scene,view,size)
	var tick:Button = form.remember
	for pair in [["normal","font_color"],["pressed","font_pressed_color"],["hover_pressed","font_hover_pressed_color"]]:
		var value := least(tick,pair[0],tick.get_theme_color(pair[1]),scene,view)
		check(value>=LEAST,"%s Ghi nhớ tài khoản (%s) %.2f"%[size,pair[0],value])
	for page in ["register","recover"]:
		access.open(page)
		ui.layout(view)
		await process_frame
		check(ui.login_scene.is_visible_in_tree() and access.modal.color.a==0,"%s thẻ %s mất hình nền"%[size,page])
		check(form.is_visible_in_tree() and ui.form.modulate.a==0,"%s thẻ %s còn lộ ô đăng nhập phía sau"%[size,page])
		for field in access.entries.values():
			if field.is_visible_in_tree():
				check_field(field,scene,view,size)
		access.render({"error":"Tên đăng nhập không hợp lệ!"})
		var value := least(access.feedback,"normal",access.feedback.get_theme_color("font_color"),scene,view)
		check(value>=LEAST,"%s câu báo lỗi %.2f"%[size,value])
	access.render({"page":"email","address":"a@example.org"})
	check(contrast(Color.WHITE,Color.WHITE.blend(access.modal.color))>=LEAST,"%s trang mã kiểm tra"%size)
	access.cancel()
	ui.layout(view)
	check(ui.form.modulate.a==1 and not access.covering(),"%s về thẻ Đăng nhập phải thấy lại ô"%size)
	# Bị đẩy khỏi màn đăng nhập khi thẻ còn mở thì màn sau vẫn phải hiện.
	access.open("register")
	ui.show_session({"phase":"roster","role":0,"name":"","enabled":true})
	ui.layout(view)
	check(ui.form.modulate.a==1,"%s màn chọn nhân vật bị ẩn theo thẻ Đăng ký"%size)
	ui.free()

func check_field(field:LineEdit,scene:Image,view:Vector2,size:Vector2i):
	for style in ["normal","read_only"]:
		for key in ["font_color","font_placeholder_color"]:
			var value := least(field,style,field.get_theme_color(key),scene,view)
			check(value>=LEAST,"%s ô %s, %s, %s: %.2f"%[size,field.placeholder_text,style,key,value])

func roster():
	var form = load("res://src/ui/account/module.gd").make()
	root.add_child(form)
	await process_frame
	var picker = form.form.picker
	var slot := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	var picked := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
	picker.skin({"slot":slot,"picked":picked})
	picker.show()
	picker.display([{"name":"An","level":1},{"name":"Bình","level":2}],{})
	var bases := []
	for i in 2:
		bases.append(picker.slots[i].button.get_children().filter(func(node): return node is TextureRect and node.show_behind_parent))
	check(bases.all(func(list): return list.size()==1 and list[0].texture==slot),"khung đang chọn không có tấm nền phía sau")
	if bases[0] and bases[1]:
		check(bases[0][0].visible and not bases[1][0].visible,"chỉ khung đang chọn cần thêm tấm nền")
		picker.select(1)
		check(bases[1][0].visible and not bases[0][0].visible,"tấm nền không theo nhân vật vừa chọn")
	# Bảng tên màu kem của màn tạo nhân vật.
	var field:LineEdit = form.form.creation.field
	for key in ["font_color","font_placeholder_color"]:
		var value := contrast(field.get_theme_color(key),Color("f2e9e1"))
		check(value>=LEAST and field.get_theme_constant("outline_size")==0,"ô tên nhân vật, %s: %.2f"%[key,value])
	form.free()
