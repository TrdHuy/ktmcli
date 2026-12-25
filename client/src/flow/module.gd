# Cửa của flow.
const Flow = preload("contract/flow.gd")
const Accounts = preload("contract/accounts.gd")
const Setup = preload("contract/setup.gd")
const Plan = preload("contract/plan.gd")
const Verdict = preload("contract/verdict.gd")
const Dialog = preload("contract/dialog.gd")
const AccountPage = preload("contract/account_page.gd")

static func make() -> Flow:
	return preload("flow.gd").new()
