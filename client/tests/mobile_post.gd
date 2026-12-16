extends RefCounted

static func run(root,camera):
	root.add_child(camera)
	assert(camera.sizes(Vector2i(1920,1080))==[Vector2i(1920,1080),Vector2i(480,270),Vector2i(240,135),Vector2i(480,270)])
	assert(camera.sizes(Vector2i(1001,501))[2]==Vector2i(125,62))
	assert(camera.sizes(Vector2i(4,4))[2]==Vector2i.ONE)
	var medium:Dictionary = camera.Volume.layout(Vector2i(1920,1080),2)
	var high:Dictionary = camera.Volume.layout(Vector2i(1920,1080),3)
	assert(medium.levels==3 and medium.sizes==[Vector2i(1920,1080),Vector2i(960,540),Vector2i(480,270),
		Vector2i(240,135),Vector2i(480,270),Vector2i(960,540)])
	assert(high.levels==6 and high.sizes[6]==Vector2i(30,16))
	assert(is_equal_approx(medium.radius,0.4534453) and is_equal_approx(high.radius,0.7034453))
	for quality in [2,3,1,0]:
		camera.configure(quality)
		if quality:
			assert(camera.output and camera.buffers.size()>=2)
			var original = camera.buffers[0]
			camera.configure(quality)
			assert(camera.buffers.front()==original)
		else:
			assert(camera.buffers.is_empty() and not camera.output)
	camera.free()
	print("PASS mobile and volume profile dimensions, diffusion, quality changes and bypass")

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
		# The scene is authored in Gamma. Threshold directly in that space.
		var energy := maxf(0.0,sample(row,u)-0.5)
		var expected := baseline.get_pixel(x,180).r+energy*0.3
		assert(absf(actual[x]-expected)<=0.009,"composite pixel %d expected %f got %f"%[x,expected,actual[x]])
	assert(actual[100]>baseline.get_pixel(100,180).r+0.02)
	assert(is_equal_approx(actual[500],baseline.get_pixel(500,180).r))
	var base := baseline.get_pixel(100,180)
	var green := base.g+0.3*(base.r-0.5)*base.g/base.r
	assert(absf(image.get_pixel(100,180).g-green)<=0.009)
	for level in [0,1,2,1,3]:
		camera.configure(level)
		if level in [2,3]:
			camera.output.material.set_shader_parameter("mobile_gamma",false)
		await RenderingServer.frame_post_draw
		var current:Image = root.get_texture().get_image()
		if level in [2,3]:
			assert(current.get_pixel(40,40)==baseline.get_pixel(40,40))
			check_volume(baseline,current,camera.Volume.layout(baseline.get_size(),level),false)
			camera.output.material.set_shader_parameter("mobile_gamma",true)
			await RenderingServer.frame_post_draw
			check_volume(baseline,root.get_texture().get_image(),camera.Volume.layout(baseline.get_size(),level),true)
		else:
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
	camera.configure(3)
	root.size = Vector2i(703,411)
	await RenderingServer.frame_post_draw
	camera.configure(3)
	await RenderingServer.frame_post_draw
	assert(camera.extent==root.size and camera.buffers[1].size==Vector2i(351,205))
	assert(camera.buffers.back().size==camera.buffers[1].size)
	assert(root.get_texture().get_image().get_pixel(150,150)==baseline.get_pixel(500,180))
	ui.free()
	camera.free()
	print("PASS GPU mobile bloom scanlines, hard knee, color, HUD isolation and quality toggles")
	print("PASS GPU volume bloom, both gamma variants, independent level sums and odd resize")

# Evaluate a uniform-height stripe through the independent sum-of-levels formula.
static func box(source:PackedFloat32Array,width:int,radius:float) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i in width:
		var x := (i+0.5)*source.size()/width-0.5
		values.append((sample(source,x-radius)+sample(source,x+radius))*0.5)
	return values

static func check_volume(base:Image,current:Image,plan:Dictionary,mobile:bool):
	var row := scan(base)
	var expected := row
	var layers := []
	for i in plan.levels:
		expected = box(expected,plan.sizes[i+1].x,1.0)
		if i==0:
			var knee := 0.7874123*0.5+0.00001
			for j in expected.size():
				var excess := expected[j]-0.7874123
				expected[j] = maxf(excess,pow(clampf(excess+knee,0,2*knee),2)/(4*knee))
		layers.append(expected)
	for i in range(plan.levels-2,-1,-1):
		expected = box(expected,layers[i].size(),plan.radius)
		for j in expected.size():
			expected[j] += layers[i][j]
	expected = box(expected,row.size(),plan.radius)
	var actual := scan(current)
	for i in actual.size():
		var halo := expected[i]*0.148698355
		var value := sqrt(row[i]*row[i]+halo) if mobile else Color(Color(row[i],0,0).srgb_to_linear().r+halo,0,0).linear_to_srgb().r
		assert(absf(actual[i]-value)<=0.015,"profile %d sample %d, %.3f / %.3f"%[plan.levels,i,actual[i],value])
