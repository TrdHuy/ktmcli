extends "role_panel_capture.gd"
# Chụp bảng Thiết Lập trong chính client, ngay sau khi mở. Chạy như role_panel_capture.gd.

func run():
	if not await enter():
		return
	var settings = ui.settings
	settings.show()
	settings.open([100,100,300,0,0,0,0,0,0,0,0,0,0,0,1])
	await step(20)
	await shoot("thiet-lap")
	for index in [10,12,13]:
		await click(settings.controls[index])
	await shoot("thiet-lap-bam-cot-ba")
	print("PASS captured settings panel ",[10,12,13].map(func(i): return settings.controls[i].button_pressed))
	quit()
