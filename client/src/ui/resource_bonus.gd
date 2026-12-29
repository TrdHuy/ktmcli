extends Control

const Markup = preload("markup.gd")
const ItemBox = preload("item_box.gd")
var state := preload("resource_bonus_state.gd").new()
var launch := Button.new()
var box := Panel.new()
var info := RichTextLabel.new()
var warning := RichTextLabel.new()
var awards := HBoxContainer.new()
var scroll := ScrollContainer.new()
var bar := preload("progress_text.gd").new()
var summary := Label.new()
var download := Button.new()
var later := Button.new()
var claim := Button.new()
var close := Button.new()
var prompt := preload("decision_popup.gd").new()
var notice := Label.new()
var events := []
var suspended := false
var tasks := preload("frame_tasks.gd").new()
var auto_close
var sheet:Texture2D
var glow:AtlasTexture
var elapsed := 0.0
const Kit = preload("kit.gd")
const ART := Kit.RIMS+["chung/nen","chung/khung","chung/bien_tieu_de","chung/day_treo","chung/nut_dong","chung/nut_chinh","chung/nut_phu","chung/nut_khoa",
	"chung/tien_do_khung","chung/tien_do_ruot","hud/can_num"]
var kit = null

func place(node:Control,rect:Rect2):
	box.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _ready():
	hide()
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(launch)
	launch.size = Vector2(153,149)
	launch.add_theme_font_size_override("font_size",40)
	launch.add_theme_color_override("font_color",Color("fff000"))
	launch.pressed.connect(func(): box.visible = not box.visible)
	add_child(box)
	box.size = Vector2(843,769)
	box.hide()
	box.visibility_changed.connect(update_timer)
	place(close,Rect2(751.2,-8.2,100,100))
	place(download,Rect2(167.5,639.5,250,75))
	place(later,Rect2(453.5,639.5,250,75))
	place(claim,Rect2(296.5,639.5,250,75))
	close.pressed.connect(box.hide)
	later.pressed.connect(box.hide)
	download.pressed.connect(start)
	claim.pressed.connect(request_award)
	for label in [info,warning]:
		label.bbcode_enabled = true
		label.scroll_active = false
		Markup.resize(label,29)
		label.add_theme_constant_override("line_separation",-4)
	place(info,Rect2(35.5,84.7,772,114.5))
	place(warning,Rect2(35.5,199.2,772,92))
	warning.add_theme_color_override("default_color",Color("00ffc7"))
	warning.text = "[color=orange][u]Lưu ý:[/u][/color] Quá trình tải sẽ [color=yellow]ảnh hưởng[/color] chút đến trải nghiệm Game."
	var title := Label.new()
	title.text = "Danh sách vật phẩm có thể nhận khi tải xong:"
	for label in [title,summary]:
		label.add_theme_font_size_override("font_size",30)
		label.add_theme_color_override("font_color",Color("f6ff00"))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(summary,Rect2(80.5,305.2,682,50))
	place(bar,Rect2(80.5,360,682,49))
	bar.report.add_theme_font_size_override("font_size",34)
	place(title,Rect2(80.5,426,682,50))
	place(scroll,Rect2(80.5,483.5,682,120))
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	awards.add_theme_constant_override("separation",20)
	scroll.add_child(awards)
	add_child(notice)
	notice.hide()
	add_child(prompt)
	prompt.dialog.accept.pressed.connect(resolve)
	prompt.dialog.cancel.pressed.connect(dismiss)

func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for label in box.get_children():
		if label is Label:
			kit.write(label,Kit.TEXT,32,Kit.GOLD if label==summary else Kit.INK)
	for label in [info,warning]:
		kit.write(label,Kit.TEXT,31)
		label.add_theme_constant_override("line_separation",-9)
	warning.text = Kit.on_paper(warning.text)
	kit.backdrop(box,"Quà tải lần đầu",Rect2(-20,0,box.size.x+40,box.size.y+10))
	kit.progress(bar,bar.report,34)
	kit.symbol(close,"chung/nut_dong",64)
	kit.button(download,"chung/nut_chinh",32)
	kit.button(claim,"chung/nut_chinh",32)
	kit.button(later,"chung/nut_phu",32,Kit.INK)
	download.text = "Xác nhận tải"
	later.text = "Để sau"
	claim.text = "Nhận"
	kit.symbol(launch,"hud/can_num",150)                      # chữ phần trăm nằm đè lên giữa viên ngọc
	launch.icon = null
	var gem:TextureRect = kit.picture("hud/can_num",Rect2(Vector2.ZERO,launch.size))
	gem.show_behind_parent = true
	launch.add_child(gem)
	kit.write(launch,Kit.TITLE,44,Kit.CREAM)
	for state in Kit.STATES.slice(1)+["focus"]:
		launch.add_theme_color_override("font_%s_color"%state,Kit.CREAM)
	launch.add_theme_constant_override("outline_size",8)
	launch.add_theme_color_override("font_outline_color",Kit.EDGE)
	kit.caption(notice,22)

func layout(view:Vector2):
	var ratio := minf(view.x/2230.0,view.y/1080.0)
	box.scale = Vector2.ONE*ratio
	box.position = Vector2(view.x,0)+Vector2(-1317.5,216.5)*ratio
	launch.scale = box.scale
	launch.position = Vector2(view.x,0)+Vector2(-730,340)*ratio        # dưới cụm nút chức năng, bên trái nút thu gọn kể cả khi có mép an toàn
	notice.position = Vector2(view.x/2-201,58)

func style(node:Control,key:String,rect:Rect2,inset:=0.0):
	if not sheet:
		node.remove_theme_stylebox_override(key)
		return
	var skin := StyleBoxTexture.new()
	skin.texture = sheet
	skin.region_rect = rect
	skin.set_expand_margin_all(-inset)
	node.add_theme_stylebox_override(key,skin)

func decorate(button:Button,label:String,rect:Rect2,inset:=0.0):
	button.text = "" if sheet else label
	for key in ["normal","disabled","hover","pressed"]:
		style(button,key,rect,inset)

func setup(textures:Dictionary):
	if kit:
		return
	sheet = textures.get("resource_bonus")
	style(box,"panel",Rect2(0,0,843,769))
	style(bar,"background",Rect2(0,844,682,49))
	style(bar,"fill",Rect2(682,844,20,41),4)
	decorate(download,"Tải ngay",Rect2(0,769,250,75))
	decorate(later,"Tải sau",Rect2(250,769,250,75))
	decorate(claim,"Nhận",Rect2(500,769,250,75))
	decorate(close,"Đóng",Rect2(843,0,64,64),18)
	decorate(launch,"",Rect2(750,769,153,149))
	glow = null
	if sheet:
		glow = AtlasTexture.new()
		glow.atlas = sheet
		elapsed = 0
		draw_frame()

func draw_frame():
	var index := floori(elapsed*15)
	glow.region = Rect2(index%6*150,918+floori(index/6.0)*150,150,150)

func update_timer():
	set_process(not suspended and (auto_close!=null or (box.is_visible_in_tree() and glow!=null and awards.get_child_count()>0)))

# Let an in-flight pack complete. Hold the next request and any retry
# dialog until the map is playable again.
func suspend(value:bool):
	if value==suspended:
		return
	suspended = value
	visible = not suspended and state.phase!="closed"
	if suspended:
		prompt.close()
	elif state.phase in ["retry","unpack"]:
		show_failure()
	update_timer()

func drain() -> Array:
	if suspended:
		return []
	var pending := events
	events = []
	return pending

func add_award(id:int,count:int,item:Dictionary,icons:Dictionary,textures:Dictionary,appearance:Dictionary):
	var button := ItemBox.new()
	awards.add_child(button)
	if kit:
		kit.cell(button)
	button.custom_minimum_size = Vector2(120,120)
	var tile:String = item.get("IconBundleDir","")+"/"+item.get("Icon","")
	var row := {2:id,9:count,10:1,12:100,13:int(item.get("Series",-1))}
	var gear:bool = item.get("IsEquip",false)
	button.display({"source":row,"id":id,"count":count,"name":item.Name,"equip":gear,
		"strong":100 if gear else -1,"tier":appearance.get("tier",0),"blocked":appearance.get("blocked",false),
		"icon":icons.get(tile,icons.get("Icon/EquipIcon1.unity3d/hoicham",[]))},textures,false)
	button.pressed.connect(inspect.bind(row))
	if glow:
		var effect := TextureRect.new()
		effect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		effect.mouse_filter = MOUSE_FILTER_IGNORE
		effect.texture = glow
		effect.position = Vector2(-10,-10)
		effect.size = Vector2(140,140)
		button.add_child(effect)

func inspect(row:Dictionary):
	if box.visible:
		events.append({"op":"inspect_item","row":row})

func receive(data,missing:Array,items:Dictionary={},icons:Dictionary={},textures:Dictionary={},gear:Dictionary={}):
	if not state.open(data,missing):
		if state.phase=="closed":
			dismiss()
		return
	setup(textures)
	if data.get(2) is Array:
		for entry in data[2]:
			var id := int(entry.get(1,0))
			if items.has(str(id)):
				add_award(id,entry.get(2,0),items[str(id)],icons,textures,gear.get(id,{}))
	scroll.scroll_horizontal = 0
	visible = not suspended
	box.show()
	refresh()

func dismiss():
	if auto_close:
		tasks.cancel(auto_close)
		auto_close = null
	state.close()
	hide()
	box.hide()
	prompt.close()
	notice.hide()
	for cell in awards.get_children():
		awards.remove_child(cell)
		cell.queue_free()
	glow = null
	sheet = null
	set_process(false)
	events.clear()

func refresh():
	launch.text = "%d%%"%state.overall()
	bar.set_progress(state.percent)
	summary.text = state.summary()
	download.visible = state.phase=="ready"
	later.visible = download.visible
	claim.visible = not download.visible
	claim.disabled = state.phase!="done" or not state.can_claim
	claim.modulate = Color("999999") if claim.disabled and not kit else Color.WHITE
	if not state.can_claim:
		info.text = "Bạn [color=yellow]đã nhận quà[/color] trước đó, [color=green]không thể[/color] nhận thêm phần quà nữa!"
	elif state.phase=="done":
		info.text = "Tải xuống [color=green]hoàn tất[/color], bạn có thể [color=orange]nhận được[/color] các [color=yellow]phần quà[/color] bên dưới. Ấn [color=orange]Nhận[/color] để nhận quà."
	else:
		info.text = "Để trải nghiệm tốt hơn, bạn cần tải đủ [color=yellow]tài nguyên[/color]. Sau khi [color=orange]tải xong[/color] sẽ nhận được [color=green]phần quà nhỏ[/color], với [color=yellow]mỗi nhân vật[/color] chỉ được nhận [color=green]một lần[/color] duy nhất."
	if kit:
		info.text = Kit.on_paper(info.text)

func request_award():
	if state.phase=="done" and state.can_claim:
		events.append({"op":"bonus_claim"})

func start():
	var action := state.next()
	if not action.is_empty():
		events.append(action)
		refresh()

func progress(token:int,value:int,checking:=false):
	var previous := state.verifying
	state.progress(token,value,checking)
	if previous!=state.verifying:
		launch.text = "%d%%"%state.overall()
		summary.text = state.summary()
	bar.set_progress(state.percent)

func finish(token:int,status:String="ok"):
	if not state.finish(token,status):
		return
	if state.phase=="ready":
		start()
		return
	refresh()
	if state.phase in ["retry","unpack"]:
		if not suspended:
			show_failure()
	elif not state.can_claim:
		notice.text = "Tải hoàn tất, tự động đóng khung sau 5 giây!"
		notice.show()
		auto_close = tasks.timeout(5.0)
		update_timer()

func show_failure():
	var file:String = state.files[state.completed].name
	var retry:bool = state.phase=="retry"
	var title := "Lỗi tải tài nguyên" if retry else "Lỗi giải nén"
	var message := "Có lỗi khi tải xuống File %s, có muốn tải lại không?" if retry else "Giải nén %s bị lỗi. Hãy thử tải lại vào lần đăng nhập tiếp theo."
	prompt.confirm(title,message%file,{"token":state.token},[],retry)

func resolve():
	var reply := prompt.confirmed()
	if suspended or reply.get("token")!=state.token:
		return
	if state.phase=="retry":
		start()
	else:
		dismiss()

func _process(delta:float):
	if glow and box.visible:
		var previous := floori(elapsed*15)
		elapsed = fmod(elapsed+delta,2.0)
		if previous!=floori(elapsed*15):
			draw_frame()
	if auto_close and auto_close in tasks.advance(delta):
		dismiss()
