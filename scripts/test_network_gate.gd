extends SceneTree

# MainGame.Start checks reachability before the version file: no network
# quits after the dialog, mobile data warns and continues, and anything else
# (including an unknown platform answer) starts the update without a dialog.
const Gate = preload("res://app/boot/network_gate.gd")

func _initialize():
	assert(preload("res://infra/platform/reachability.gd").status()=="unknown")
	var none := Gate.dialog("none")
	assert(none.title=="Lỗi kết nối" and none.content.begins_with("Trò chơi yêu cầu có kết nối mạng"))
	assert(none.ok=={"op":"answer_network","accepted":false} and none.cancel==null)
	var carrier := Gate.dialog("carrier")
	assert(carrier.title=="Chú ý" and carrier.content.ends_with("sử dụng kết nối WiFi để trải nghiệm trò chơi tốt hơn."))
	assert(carrier.ok=={"op":"answer_network","accepted":true} and carrier.cancel==null)
	for other in ["local","unknown",""]:
		assert(Gate.dialog(other).is_empty())
	var flow = preload("res://app/flow.gd").new()
	for answer in [none.ok,carrier.ok]:
		assert(flow.decide(answer)=="answer_network" and flow.phase=="guest")
	assert(flow.decide({"op":"answer_network"})=="")
	print("PASS network gate ",ProjectSettings.get_setting("ktmcore/session","script"))
	quit()
