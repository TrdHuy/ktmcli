# Bảng nhập đồ và ô mã quà dùng chung một chỗ trên màn hình. Bảng bị che giữ chữ và chỗ cuộn của nó ở đây.
extends RefCounted

var state
var form
var covered := []
var visit := 0

func _init(shared):
	state = shared
	form = shared.view.submission

func show(data:Dictionary):
	var saved := {}
	if visit!=state.visit:
		visit = state.visit
		covered.clear()
	if data.fresh:
		if form.visible:
			covered.append({"gift":form.code.visible,"code":form.code.text,"scroll":form.bag.scroll_horizontal})
		elif covered and covered.back().gift==data.gift:
			saved = covered.pop_back()
	if form.preview:
		state.view.item_details.hide()
		form.preview = false
	state.putting = false
	form.display({} if data.gift else data.state,data.fresh)
	if not data.fresh:
		return
	if data.gift:
		form.code.text = saved.get("code","")
	else:
		form.bag.scroll_horizontal = saved.get("scroll",0)
