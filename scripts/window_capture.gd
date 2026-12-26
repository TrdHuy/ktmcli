extends "role_panel_capture.gd"
# Chụp một bảng trong chính client. Chạy như role_panel_capture.gd, thêm --panel=<tên trong OPENERS>.

const OPENERS := {"tiem-nang":"points"}

func run():
	var panel := option("panel")
	if not OPENERS.has(panel):
		push_error("SCRIPT ERROR chọn --panel trong "+str(OPENERS.keys()))
		quit(1)
		return
	if not await enter():
		return
	await call(OPENERS[panel])
	print("PASS captured ",panel)
	quit()

func points():
	var profile = ui.profile
	profile.events.append({"op":"profile"})
	if not await until(func(): return profile.panel.visible,"bảng Nhân Vật"):
		return
	await step(60)
	await click(profile.points)
	await shoot("tiem-nang")
	for row in [0,0,2]:
		await click(profile.allocation.rows[row][2])
	await shoot("tiem-nang-da-cong")
