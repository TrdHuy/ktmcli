# Cửa của ui.
const Ui = preload("contract/ui.gd")
const Screen = preload("contract/screen.gd")
const Panels = preload("contract/panels.gd")
const Actions = preload("contract/actions.gd")
const Intent = preload("contract/intent.gd")
const Hit = preload("contract/hit.gd")
const Surface = preload("contract/surface.gd")
const PanelView = preload("contract/panel_view.gd")
const Scene = preload("contract/scene.gd")
const Targets = preload("contract/targets.gd")
const Dialog = preload("contract/dialog.gd")
const AccountPage = preload("contract/account_page.gd")

static func make() -> Ui:
	return preload("ui.gd").new()
