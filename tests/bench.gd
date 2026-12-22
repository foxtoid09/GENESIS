extends RefCounted


static func experiment(hud: Node, stacks: Dictionary) -> void:
	var bench: Node = hud.craft_panel
	for id: String in stacks:
		for i: int in stacks[id]:
			var button: Button = bench.items[id]
			assert(button.visible and not button.disabled)
			button.pressed.emit()
	assert(not bench.combine.disabled)
	bench.combine.pressed.emit()
