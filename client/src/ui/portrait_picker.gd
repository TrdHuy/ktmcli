extends ColorRect

const DESIGN := Vector2(2230,1080)
const CELL := Vector2(180,180)
# Hình của bộ Thủy Mặc bảng này cần, xem kit.gd.
const ART := ["chung/khung_hop_thoai","chung/bien_tieu_de","chung/nut_dong","hud/khung_chan_dung"]
var kit = null
var title := Label.new()
var frame := Panel.new()
var scroll := ScrollContainer.new()
var list := GridContainer.new()
var close := Button.new()

func _ready():
	hide()
	color = Color(0,0,0,0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(frame)
	frame.size = Vector2(700,400)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("201e1c")
	frame.add_theme_stylebox_override("panel",surface)
	title.text = "Chọn biểu tượng nhân vật"
	title.position = Vector2(37.19,32)
	title.size = Vector2(515.62,50)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",34)
	title.add_theme_color_override("font_color",Color("ffdf92"))
	frame.add_child(title)
	frame.add_child(close)
	close.position = Vector2(600,0)
	close.size = Vector2(100,100)
	close.flat = true
	close.text = "×"
	close.add_theme_font_size_override("font_size",53)
	close.pressed.connect(hide)
	frame.add_child(scroll)
	scroll.position = Vector2(37.19,132)
	scroll.size = Vector2(629.1095,230.9003)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 6
	scroll.add_child(list)
	list.columns = 3
	list.add_theme_constant_override("h_separation",43)
	list.add_theme_constant_override("v_separation",43)
	resized.connect(layout)
	layout()

# Thay hình và font, không đổi chỗ hay cỡ của nút và vùng cuộn. Bộ hình thiếu món nào thì giữ nguyên bảng cũ.
func dress(next):
	if kit or not next.ready(ART):
		return
	kit = next
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_theme_stylebox_override("panel",kit.box("chung/khung_hop_thoai",0.5))
	var plate:Panel = kit.panel("chung/bien_tieu_de",Rect2(80,-14,540,82))
	frame.add_child(plate)
	frame.move_child(plate,0)
	kit.write(title,kit.TITLE,38,kit.CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit.place(title,plate.get_rect())
	kit.symbol(close,"chung/nut_dong",74)

# Chân dung của bộ là đĩa tròn nằm dưới khung, chiếm 0,7 bề rộng khung. Nút vẫn nhận chạm cả ô.
func show_face(button:TextureButton,picture:Texture2D):
	if not kit:
		button.texture_normal = picture
		return
	var disc := TextureRect.new()
	disc.texture = picture
	disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	button.add_child(kit.place(disc,Rect2(27.1,24.6,128,128)))
	button.add_child(kit.picture("hud/khung_chan_dung",Rect2(0,2,180,175)))

func layout():
	frame.scale = Vector2.ONE*minf(size.x/DESIGN.x,size.y/DESIGN.y)
	frame.position = (size-frame.size*frame.scale)/2

func open():
	if visible:
		return
	show()
	scroll.scroll_vertical = 0
