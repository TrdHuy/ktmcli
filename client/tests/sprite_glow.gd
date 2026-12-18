extends RefCounted

# Reference over an opaque black background. Values above 1 clamp after
# premultiplication, including on partially transparent sprite edges.
static func pixel(image:Image,x:int,y:int,source:Color,gain:Vector3):
	var actual := image.get_pixel(x,y)
	for channel in 3:
		var expected := minf(1.0,source[channel]*source.a*(1+gain[channel]*pow(source.a,2)))
		assert(absf(actual[channel]-expected)<0.009,"%d,%d channel %d expected %f got %f"%[x,y,channel,expected,actual[channel]])

static func gpu(root:Window,model,inspection):
	root.size = Vector2i(192,128)
	root.content_scale_size = root.size
	var effect = model.new()
	var layer := Node2D.new()
	root.add_child(layer)
	var image := Image.create(64,32,false,Image.FORMAT_RGBA8)
	image.fill(Color(0.6,0.5,0.3,0.5))
	image.fill_rect(Rect2i(32,0,32,32),Color(0.1,0.5,0.3,1))
	var sheet := ImageTexture.create_from_image(image)
	var style := {"category":11,"star":Color.WHITE,"threshold":50,"to":Color(1,0,0,0.5)}
	var left := [0,sheet,[0,0,32,32,0,0],8]
	var right := [0,sheet,[32,0,32,32,32,0],9]
	var data := {"elapsed":0.0,"outfit":[left,right],"glow":style}
	var other := {"category":11,"star":Color.WHITE,"threshold":20,"to":Color(0,1,0,0.5)}
	data.players = [{"id":17,"glow":other,"parts":[left]}]
	layer.material = effect.begin(data)
	data.elapsed = 1.0
	effect.begin(data)
	var a = effect.batch(0,left,Vector2.ZERO,Color.WHITE)
	var b = effect.batch(0,right,Vector2.ZERO,Color.WHITE)
	# The shared material binds the atlas at draw time. Equal UVs must
	# not pin the first hand's texture or its tint onto another actor.
	var second := Image.create(64,32,false,Image.FORMAT_RGBA8)
	second.fill(Color(0.25,0.6,0.8,0.75))
	var swap := [0,ImageTexture.create_from_image(second),left[2],8]
	var tint := Color(0.8,0.5,0.9,0.75)
	var c = effect.batch(17,swap,Vector2(80,40),tint)
	assert(c.mesh==a.mesh and c!=a)
	var drawn := {"texture":swap[1],"batch":c}
	layer.draw.connect(func():
		layer.draw_rect(Rect2(0,0,192,128),Color.BLACK)
		layer.draw_multimesh(a,sheet)
		layer.draw_multimesh(b,sheet)
		layer.draw_multimesh(drawn.batch,drawn.texture)
		layer.draw_texture(sheet,Vector2(70,0)))
	var preview:Dictionary = inspection.preview([[left,right]],style)
	var card := Node2D.new()
	card.material = preview.material
	assert(card.material==layer.material)
	card.position = Vector2(0,40)
	root.add_child(card)
	card.draw.connect(func():
		for part in preview.frames[0].values():
			card.draw_multimesh(part.mesh,sheet))
	await RenderingServer.frame_post_draw
	var output := root.get_texture().get_image()
	var edge := image.get_pixel(16,16)
	var solid := image.get_pixel(48,16)
	for y in [16,56]:
		pixel(output,16,y,edge,Vector3(12.5,0,0))
		pixel(output,48,y,solid,Vector3(12.5,0,0))
	pixel(output,96,56,second.get_pixel(16,16)*tint,Vector3(0,2,0))
	pixel(output,86,16,edge,Vector3.ZERO)
	pixel(output,118,16,solid,Vector3.ZERO)
	drawn.texture = sheet
	drawn.batch = effect.batch(17,left,Vector2(80,40),Color.WHITE)
	assert(drawn.batch==c)
	layer.queue_redraw()
	await RenderingServer.frame_post_draw
	output = root.get_texture().get_image()
	pixel(output,96,56,edge,Vector3(0,2,0))
	pixel(output,16,16,edge,Vector3(12.5,0,0))
	# A brightness change rebuilds only that actor's properties.
	other.threshold = 10
	data.elapsed = 1.1
	assert(effect.begin(data)==card.material)
	assert(not effect.batch(17,left,Vector2.ZERO,Color.WHITE))
	data.elapsed = 1.4
	effect.begin(data)
	drawn.batch = effect.batch(17,left,Vector2(80,40),Color.WHITE)
	assert(drawn.batch!=c and effect.batch(0,left,Vector2.ZERO,Color.WHITE)==a)
	layer.queue_redraw()
	await RenderingServer.frame_post_draw
	output = root.get_texture().get_image()
	pixel(output,96,56,edge,Vector3(0,0.5,0))
	pixel(output,16,56,edge,Vector3(12.5,0,0))
	layer.free()
	card.free()
	print("SpriteGlow GPU PASS")
