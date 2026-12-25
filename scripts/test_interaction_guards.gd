extends SceneTree

const Codec = preload("res://src/infra/network/driver/proto.gd")
const Exchange = preload("res://src/game/exchange.gd")

func _initialize():
	verify.call_deferred()

func verify():
	preload("res://tests/contact_details.gd").run(root,preload("res://src/ui/friends.gd"),preload("res://src/infra/network/driver/friends.gd"),preload("res://src/infra/network/driver/proto.gd"))
	preload("res://tests/profile_gear.gd").run(root,preload("res://src/ui/profile.gd"),preload("res://src/game/profile_gear.gd"),preload("res://src/infra/network/driver/bag_modify.gd"),preload("res://src/infra/network/driver/warehouse.gd"))
	preload("res://tests/exchange.gd").run(root,preload("res://src/game/field.gd"),preload("res://src/ui/trade.gd"),preload("res://src/infra/network/driver/trade.gd"),Exchange,Codec)
	preload("res://tests/npc_options.gd").run(root,preload("res://src/game/field.gd").new(),preload("res://src/game/npc_shortcut.gd").new(),
		preload("res://src/ui/npc_talk.gd").new(),preload("res://src/ui/conversation.gd").new(),preload("res://src/infra/network/driver/session.gd").new(),Codec,preload("res://src/ui/item_details.gd").new())
	preload("res://tests/bag_grid.gd").run(root,preload("res://src/game/shop.gd"),preload("res://src/game/submission.gd"),preload("res://src/game/crystals.gd"),preload("res://src/ui/trade.gd"),preload("res://src/ui/stalls.gd"))
	preload("res://tests/team_frame.gd").run(root,preload("res://src/ui/team.gd"),preload("res://src/infra/network/driver/team.gd"),preload("res://src/infra/network/driver/proto.gd"),preload("res://src/game/team_cards.gd"))
	preload("res://tests/team_applicants.gd").run(root,preload("res://src/ui/team.gd"),preload("res://src/infra/network/driver/team.gd"),preload("res://src/infra/network/driver/proto.gd"))
	preload("res://tests/enhance.gd").run(root,preload("res://src/game/enhance.gd"),preload("res://src/ui/enhance.gd"),
		preload("res://src/infra/network/driver/forge_notice.gd"),preload("res://src/infra/network/driver/forge.gd"))
	preload("res://tests/signet.gd").run(root,preload("res://src/game/signet.gd"),preload("res://src/ui/signet.gd"),
		preload("res://src/infra/network/driver/goods_notice.gd"),preload("res://src/infra/network/driver/forge.gd"),preload("res://src/infra/network/driver/proto.gd"))
	print("PASS interaction guards for invitations, equipment, exchange, NPC and inventory")
	quit()
