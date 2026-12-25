extends SceneTree

const Bar = preload("res://src/ui/loading_bar.gd")
const Loading = preload("res://src/ui/loading.gd")
const Startup = preload("res://src/ui/startup.gd")

func _initialize():
	verify.call_deferred()

func tap():
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = Vector2(640,360)
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event,true)

func verify():
	# The last icon and the first portrait both show 83%. Record both groups.
	const Assets = preload("res://src/infra/content/asset_loader.gd")
	var timings := {"clock":Time.get_ticks_usec(),"elapsed":0,"times":{},"group":9}
	var progress := {"percent":82,"measure":timings}
	await Assets.report_group(progress,9,499,500)
	assert(progress.percent==83 and timings.group==9)
	var before := Engine.get_process_frames()
	await Assets.report_group(progress,10)
	assert(timings.group==10 and timings.times.has(9))
	assert(before==Engine.get_process_frames() and progress.percent==83)
	await Assets.report_group(progress,11)
	assert(timings.times.has(10) and timings.times.size()==2)

	var view := Vector2(1280,720)
	root.size = Vector2i(view)
	var presses := []
	var behind := Button.new()
	behind.size = view
	behind.pressed.connect(func(): presses.append(true))
	root.add_child(behind)
	var start := Startup.new()
	root.add_child(start)
	start.layout(view)
	var meter := {"files":3,"complete":0,"file":"","total":9216,"done":0,"percent":0,"speed":0}
	var status := {"phase":"checking","progress":meter,"version":"2","app":1,"reason":""}
	start.display(status)
	assert(not start.visible and not start.finish_download(status))
	tap()
	assert(presses.size()==1)
	status.phase = "loading world"
	start.display(status)
	assert(start.visible and start.lines[0].text=="Đang phân tích dữ liệu...")
	assert(start.lines[1].text=="Tổng số đã tải: 0B/9KB")
	assert(start.lines[1].get_rect().get_center().is_equal_approx(view/2))
	var first := start.last_bytes_ms
	meter.merge({"file":"data/world.zip?version=2","done":1536,"percent":50,"speed":2048,"complete":1},true)
	start.update_download(meter,first+499)
	assert(start.lines[0].text=="Đang tải: world.zip." and start.lines[1].text=="Tổng số đã tải: 0B/9KB")
	assert(start.current==50 and start.total==33 and start.lines[2].text=="Tiến độ: 50% | Tốc độ: 2KB/s")
	assert(start.lines[3].text=="Tổng số đã tải: 1/3")
	start.update_download(meter,first+500)
	assert(start.lines[1].text=="Tổng số đã tải: 1.5KB/9KB")
	tap()
	assert(presses.size()==1)
	status.phase = "ready"
	assert(not start.finish_download(status))
	meter.merge({"done":9216,"complete":3,"percent":100,"speed":0},true)
	assert(not start.finish_download(status.merged({"reason":"activation"},true)))
	status.phase = "config"
	assert(start.finish_download(status))
	assert(not start.finish_download(status))
	assert(start.lines[0].text=="Đang giải nén world.zip.")
	assert(start.lines[1].text=="Tải tài nguyên thành công!" and start.current==100 and start.total==100)
	start.update_download(meter.merged({"file":"optional.dat"},true),first+501)
	assert(start.lines[0].text=="Đang tải: optional.dat.")
	status.progress = {"files":0,"complete":0}
	assert(not start.finish_download(status))
	var image := ImageTexture.create_from_image(Image.create(32,32,false,Image.FORMAT_RGBA8))
	var art := {"map_track":image,"map_fill":image,"map_handle":image,"map_back":image}
	status.background = image
	start.config_logo = image
	status.percent = 0
	start.display(status)
	assert(start.config_logo==image)
	assert(start.lines[1].get_rect().get_center().is_equal_approx(view/2+Vector2(0,230)*view.x/2230))
	assert(not start.downloading and start.current==0 and start.lines[1].text==Startup.STARTING)
	var config = preload("res://src/infra/content/asset_loader.gd")
	var measure := {"times":{},"clock":Time.get_ticks_usec()-1000,"group":0,"elapsed":0}
	assert(preload("res://src/infra/network/driver/load_performance.gd").CONFIG_NAMES.size()==config.CONFIG_GROUPS)
	status.measure = measure
	await config.report_group(status,4,1,2)
	assert(measure.times[0]>=1000 and measure.group==4 and status.percent==37)
	await config.report_group(status,4,3,4)
	assert(measure.group==4 and measure.times.size()==1 and status.percent==39)
	status.erase("measure")
	assert(status.percent==39)
	start.display(status)
	assert(start.current==39 and start.lines[2].text=="39%" and start.lines[1].text==Startup.READING)
	await config.report_group(status,config.CONFIG_GROUPS-1,99,100)
	assert(status.percent==99)
	status.erase("percent")
	status.phase = "ready"
	start.textures = art
	start.display(status)
	assert(start.current==100 and not start.downloading)
	assert(start.lines[0].text=="Phiên bản:" and start.lines[3].text=="1_2")
	assert(start.lines[1].text==Startup.CONFIG and start.lines[2].text=="100%")
	for version in ["v2","v02","v3-preview","npc","version","v-2","v+2"]:
		status.version = version
		start.display(status)
		var expected:String = {"v2":"2","v02":"02"}.get(version,version)
		assert(start.lines[3].text=="1_"+expected and status.version==version)
	start.report_config(33,"Test")
	assert(start.current==33 and start.lines[2].text=="33%" and start.lines[1].text=="Test")
	await process_frame
	start.release()
	assert(not start.visible and start.config_logo==null and start.background==null and not start.textures and start.last_bytes_ms<0)
	start.free()
	var map := Loading.new()
	root.add_child(map)
	map.layout(view)
	assert(map.message.text==Loading.DOWNLOAD and map.percent.text=="0%" and not map.title.text)
	var services = preload("res://src/infra/services.gd").new()
	root.add_child(services)
	services.loading = {"name":"Town","done":9,"total":10,"actors":false}
	map.report(services.loading_status())
	assert(map.value==90)
	for stage in ["initialize","music","components","complete"]:
		services.loading.stage = stage
		map.report(services.loading_status())
		assert(map.value==Loading.STAGES[stage][0] and map.message.text==Loading.STAGES[stage][1])
	assert(map.percent.text=="100%")
	services.loading.actors = true
	map.report(services.loading_status())
	assert(map.value==100 and not map.percent.text and map.message.text==Loading.ACTORS)
	services.free()
	map.report({"name":"Town","percent":42,"message":"Test"})
	assert(map.message.text=="Test" and map.value==42 and map.title.text=="Town")
	map.report({"name":"Town","actors":true})
	assert(map.value==42 and map.message.text==Loading.ACTORS and not map.percent.text)
	map.enable_debug = false
	map.report({"name":"Town","percent":120,"message":"Debug"})
	assert(map.message.text==Loading.DOWNLOAD and map.percent.text=="100%")
	map.report({})
	assert(not map.title.text and map.value==0 and map.percent.text=="0%")
	tap()
	assert(presses.size()==1)
	map.layout(Vector2(1920,1080))
	map.logo = image
	map.textures = art
	var center := map.size/2
	var ratio := 1920.0/2230.0
	assert(map.message.get_rect().get_center().is_equal_approx(center+Vector2(0,242)*ratio))
	assert(map.percent.get_rect().get_center().is_equal_approx(center+Vector2(0,358)*ratio))
	assert(map.title.get_rect().end.is_equal_approx(map.size-Vector2(30,30)*ratio))
	var track := Bar.slider(map.size,299,1135,43)
	assert(track.get_center().is_equal_approx(center+Vector2(0,299)*ratio))
	assert(Bar.fill(track,5*ratio,0).size.x==0 and is_equal_approx(Bar.fill(track,5*ratio,50).size.x,562.5*ratio))
	assert(is_equal_approx(Bar.handle(track,32*ratio,0).position.x,track.position.x))
	assert(is_equal_approx(Bar.handle(track,32*ratio,100).end.x,track.end.x))
	map.report({"percent":100,"actors":true})
	await process_frame
	map.hide()
	tap()
	assert(presses.size()==2)
	map.free()
	behind.free()
	print("PASS loading panels, meter refresh, completion, input shield, config and actor handoff")
	quit()
