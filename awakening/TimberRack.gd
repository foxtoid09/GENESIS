extends Node3D
## Each bay holds one log. Empty hands retrieve one with E, right click withdraws while carrying.
var logs: Array[Node3D] = []
var count: int = 0
var target: Interactable
var player: Node


func build(trail: Node, stored: int = 0, preview: bool = false) -> void:
	player = trail.player
	for x: float in [-.68,.68]:
		for z: float in [-.36,.36]:
			FieldModels.beam(self,Vector3(x,-.08,z),Vector3(x,1.14,z),.072,trail.bark)
			FieldModels.beam(self,Vector3(x,.1,z),Vector3(x,.5,-z),.04,trail.bark)
			FieldModels.beam(self,Vector3(x,.88,z),Vector3(x,.97,z),.082,trail.stem)
		FieldModels.beam(self,Vector3(x,.24,-.46),Vector3(x,.24,.46),.075,trail.bark)
	for z: float in [-.3,.3]:
		FieldModels.beam(self,Vector3(-.81,.19,z),Vector3(.81,.19,z),.075,trail.bark)
	if preview:
		return
	for i: int in 6:
		var log_node: Node3D = FieldModels.beam(self,Vector3(-.94,0,0),Vector3(.94,0,0),.14,trail.bark,.14)
		log_node.position = Vector3(0, .43+.276*floori(i/2.0), -.145+.29*(i%2))
		logs.append(log_node)
	target = trail._area(self,1.34,.66,"")
	target.interacted.connect(func(_actor: Node3D) -> void: transfer(false))
	trail._solid(self,Vector3(0,.42,0),.45,.85)
	count = stored
	refresh()


func transfer(withdraw: bool) -> void:
	if not withdraw and count < 6 and player.inventory.remove_item("wood_log",1):
		count += 1
	elif count > 0 and player.inventory.exchange({}, {"wood_log":1}):
		count -= 1
	refresh()


func refresh() -> void:
	for i: int in logs.size():
		logs[i].visible = i < count
	target.prompt_text = "Timber %d/6   ·   E  Store   ·   RMB  Take" % count
