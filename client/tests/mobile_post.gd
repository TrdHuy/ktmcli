extends RefCounted

static func run(root,camera):
	root.add_child(camera)
	assert(camera.sizes(Vector2i(1920,1080))==[Vector2i(1920,1080),Vector2i(480,270),Vector2i(240,135),Vector2i(480,270)])
	assert(camera.sizes(Vector2i(1001,501))[2]==Vector2i(125,62))
	assert(camera.sizes(Vector2i(4,4))[2]==Vector2i.ONE)
	for quality in [0,2,3]:
		camera.configure(quality)
		assert(camera.buffers.is_empty() and not camera.output)
	camera.free()
	print("PASS mobile post-process sizes and bypass levels")

# The fixture uses vertical bands so a scanline is enough to verify all three
# bilinear passes independently of the GPU sampler implementation.
static func sample(row:PackedFloat32Array,x:float) -> float:
	var a := floori(x)
	return lerpf(row[clampi(a,0,row.size()-1)],row[clampi(a+1,0,row.size()-1)],x-a)

static func scan(image:Image) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for x in image.get_width():
		values.append(image.get_pixel(x,image.get_height()/2).r)
	return values

static func filtered(source:PackedFloat32Array,count:int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i in count:
		var x := (i+0.5)*source.size()/count-0.5
		values.append((sample(source,x-0.7)+sample(source,x+0.7))*0.5)
	return values

static func block(canvas,at:Vector2,span:Vector2,color:Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = at
	rect.size = span
	rect.color = color
	canvas.add_child(rect)
	return rect

# Run in an isolated window with the GL compatibility renderer.
static func gpu(root,camera):
	root.size = Vector2i(640,360)
	root.content_scale_size = Vector2i(1280,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.add_child(camera)
	var left := block(camera.world,Vector2.ZERO,Vector2(640,720),Color(0.81,0.36,0.04))
	block(camera.world,Vector2(640,0),Vector2(640,720),Color(0.04,0.04,0.04))
	var ui := CanvasLayer.new()
	root.add_child(ui)
	block(ui,Vector2(40,40),Vector2(100,80),Color(0.81,0.81,0.81))
	await RenderingServer.frame_post_draw
	var baseline:Image = root.get_texture().get_image()
	var row := scan(baseline)
	assert(row[319]>0.8 and row[320]<0.05)
	camera.configure(1)
	await RenderingServer.frame_post_draw
	var image:Image = root.get_texture().get_image()
	assert(image.get_pixel(40,40)==baseline.get_pixel(40,40))
	assert(camera.buffers.size()==4 and camera.extent==baseline.get_size())
	var initial = camera.buffers[0]
	camera.configure(1)
	assert(camera.buffers[0]==initial)
	for step in [1,2,3]:
		var target:Image = camera.buffers[step].get_texture().get_image()
		row = filtered(row,target.get_width())
		var pixels := scan(target)
		for i in pixels.size():
			assert(absf(row[i]-pixels[i])<=0.012,"filter %d pixel %d"%[step,i])
	var actual := scan(image)
	for x in actual.size():
		var u := (x+0.5)*row.size()/actual.size()-0.5
		var energy := maxf(0.0,sqrt(sample(row,u))-0.5)
		var expected := sqrt(baseline.get_pixel(x,180).r)+pow(energy*0.3,2)
		assert(absf(actual[x]-expected*expected)<=0.009,"composite pixel %d"%x)
	assert(actual[100]>baseline.get_pixel(100,180).r+0.02)
	assert(is_equal_approx(actual[500],baseline.get_pixel(500,180).r))
	var base := baseline.get_pixel(100,180)
	var green := sqrt(base.g)+pow(0.3*(sqrt(base.r)-0.5),2)*base.g/base.r
	assert(absf(image.get_pixel(100,180).g-green*green)<=0.009)
	for level in [0,1,2,1,3]:
		camera.configure(level)
		await RenderingServer.frame_post_draw
		var current:Image = root.get_texture().get_image()
		assert(current.get_pixel(100,180)==(image if level==1 else baseline).get_pixel(100,180))
	left.color = Color(0.04,0.04,0.04)
	camera.configure(1)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().get_pixel(100,180)==baseline.get_pixel(500,180))
	root.size = Vector2i(800,450)
	await RenderingServer.frame_post_draw
	camera.configure(1)
	await RenderingServer.frame_post_draw
	assert(camera.extent==root.size and camera.buffers[2].size==Vector2i(100,56))
	assert(root.get_texture().get_image().get_pixel(250,225)==baseline.get_pixel(500,180))
	ui.free()
	camera.free()
	print("PASS GPU mobile bloom scanlines, hard knee, color, HUD isolation and quality toggles")
