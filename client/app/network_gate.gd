extends RefCounted

const Dialog = preload("res://app/client_dialog.gd")

# MainGame.Start: without a network the game explains and quits; on mobile
# data it warns once, and OK continues to the version check.
static func dialog(status:String) -> Dictionary:
	match status:
		"none":
			return Dialog.message("Trò chơi yêu cầu có kết nối mạng, vui lòng kiểm tra và khởi động lại trò chơi.",
				"Lỗi kết nối",{"op":"answer_network","accepted":false})
		"carrier":
			return Dialog.message("Bạn đang sử dụng kết nốt trực tiếp từ các thiết bị di động. Điều này có thể làm bạn mất phí. Hệ thống khuyên bạn nên sử dụng kết nối WiFi để trải nghiệm trò chơi tốt hơn.",
				"Chú ý",{"op":"answer_network","accepted":true})
	return {}
