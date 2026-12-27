extends "item_box.gd"

const Timing = preload("sprite_timing.gd")
var glow := Timing.new()
var flash := Timing.new()
var sheet:Texture2D
var effect := -1
var amount := 0
var highlighted := false
var pulse := -1
var frame := -1
var chosen:StyleBox                                          # khung sáng của bộ Thủy Mặc, null thì dùng hình trong sheet

func dress(kit):
	kit.cell(self)
	chosen = kit.box("chung/o_dang_chon",0.42)

func configure(row:Dictionary,textures:Dictionary):
	sheet = textures.get("lucky")
	amount = row.qty
	effect = row.effect if row.effect>=0 and row.effect<7 else -1
	highlighted = false
	pulse = -1
	flash.playing = false
	glow.start(24 if effect==0 else 30,2.0 if effect>=0 else 0.0)
	frame = 0 if glow.playing else -1
	display(row if row.source else {},textures,false)
	quantity_visible = false

func play_flash():
	flash.start(4,0.2)
	pulse = 0
	queue_redraw()

func animate(delta:float):
	if glow.advance(delta):
		frame = glow.index
		queue_redraw()
	if flash.playing:
		if flash.advance(delta,false):
			pulse = flash.index
			queue_redraw()
		elif not flash.playing:
			pulse = -1
			queue_redraw()

func _draw():
	super._draw()
	if sheet and effect>=0:
		draw_texture_rect_region(sheet,Rect2((size-Vector2(106,106))/2,Vector2(106,106)),Rect2(frame*80,893+80*effect,80,80))
	if chosen and (highlighted or pulse>=0):                 # hình này có ruột nên nằm dưới món đồ
		draw_style_box(chosen,Rect2(Vector2.ZERO,size).grow(5))
		if icon:
			var extent := icon.get_size()*size.x/120.0
			draw_texture_rect(icon,Rect2((size-extent)/2,extent),false)
	label(str(amount),size.y-3,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT)
	if not chosen and (highlighted or pulse>=0):
		if sheet:
			var slot := 0 if highlighted else pulse
			draw_texture_rect_region(sheet,Rect2((size-Vector2(98,98))/2,Vector2(98,98)),Rect2(1434+slot*98,636,98,98))
		else:
			draw_rect(Rect2(Vector2.ZERO,size),Color.GOLD,false,4)
