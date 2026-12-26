# Các bước đăng ký, quên và đổi mật khẩu. Mật khẩu chỉ ở trong bộ nhớ, không ghi log.
@abstract
extends RefCounted

const AccountPage = preload("account_page.gd")

# action: register, recover, email, replace, local, refresh. AccountPage.submit khác rỗng thì gọi
# Connection.account(submit, fields) rồi đưa trả lời vào complete().
@abstract func step(action: String, fields: Dictionary) -> AccountPage
@abstract func complete(reply: Dictionary) -> AccountPage
@abstract func clear() -> void
