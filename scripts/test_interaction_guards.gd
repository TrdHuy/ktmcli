extends SceneTree

const Codec = preload("res://infra/network/driver/proto.gd")
const Exchange = preload("res://game/exchange.gd")

func _initialize():
	verify.call_deferred()

func verify():
	preload("res://tests/contact_details.gd").run(root,preload("res://ui/friends.gd"),preload("res://infra/network/driver/friends.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/profile_gear.gd").run(root,preload("res://ui/profile.gd"),preload("res://game/profile_gear.gd"),preload("res://infra/network/driver/bag_modify.gd"),preload("res://infra/network/driver/warehouse.gd"))
	preload("res://tests/exchange.gd").run(root,preload("res://game/field.gd"),preload("res://ui/trade.gd"),preload("res://infra/network/driver/trade.gd"),Exchange,Codec)
	preload("res://tests/npc_options.gd").run(root,preload("res://game/field.gd").new(),preload("res://game/npc_shortcut.gd").new(),
		preload("res://ui/npc_talk.gd").new(),preload("res://ui/conversation.gd").new(),preload("res://infra/network/driver/session.gd").new(),Codec,preload("res://ui/item_details.gd").new())
	preload("res://tests/bag_grid.gd").run(root,preload("res://game/shop.gd"),preload("res://game/submission.gd"),preload("res://game/crystals.gd"),preload("res://ui/trade.gd"),preload("res://ui/stalls.gd"))
	preload("res://tests/team_frame.gd").run(root,preload("res://ui/team.gd"),preload("res://infra/network/driver/team.gd"),preload("res://infra/network/driver/proto.gd"),preload("res://game/team_cards.gd"))
	preload("res://tests/team_applicants.gd").run(root,preload("res://ui/team.gd"),preload("res://infra/network/driver/team.gd"),preload("res://infra/network/driver/proto.gd"))
	preload("res://tests/enhance.gd").run(root,preload("res://game/enhance.gd"),preload("res://ui/enhance.gd"),
		preload("res://infra/network/driver/forge_notice.gd"),preload("res://infra/network/driver/forge.gd"))
	preload("res://tests/signet.gd").run(root,preload("res://game/signet.gd"),preload("res://ui/signet.gd"),
		preload("res://infra/network/driver/goods_notice.gd"),preload("res://infra/network/driver/forge.gd"),preload("res://infra/network/driver/proto.gd"))
	print("PASS interaction guards for invitations, equipment, exchange, NPC and inventory")
	quit()
