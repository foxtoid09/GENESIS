class_name FieldLab
extends Node3D
## Scene-local research state. Only changed cells go into the save file.
signal changed
signal preview_started

const HAVEN := Vector3(21.6,-0.35,-54.4)
const SITES := {
	"flint":[Vector2(-2,-21),Vector2(5,-35),Vector2(-8,-47),Vector2(10,-60)],
	"timber":[Vector2(3,-22),Vector2(-4,-36),Vector2(8,-43),Vector2(-4,-53)],
	"reed":[Vector2(-4,-23.7),Vector2(6,-29),Vector2(-7,-33.7),Vector2(3,-32)],
	"water_murky":[Vector2(-3,-26.8),Vector2(5,-27.8),Vector2(0,-29.1)],
	"clay":[Vector2(-5,-25.6),Vector2(7,-28.8),Vector2(-9,-33.3)],
	"seed":[Vector2(4,-36.5),Vector2(-3,-43.5),Vector2(10,-49)],
}
var world: OvergrowthWorld
var inv: InventoryComponent
var book: Dictionary = Discovery.catalogue()
var known: Dictionary = {}
var trials: Dictionary = {}
var cells: Dictionary = {}
var active: Dictionary = {}
var deposits: Dictionary = {}
var stations: Dictionary = {}
var queued_sites: Dictionary = {}
var peak_spawn_us: int = 0
var clock: float = 0
var serial: int = 0
var consulted: bool = false
var tick: float = 0
var placement: FieldPlacement


func setup(host: OvergrowthWorld) -> void:
	world = host
	inv = world.player.inventory
	world.stream.loaded.connect(_load_cell)
	world.stream.retired.connect(_retire)
	placement = FieldPlacement.new()
	placement.lab = self
	add_child(placement)
	for npc: Node in get_tree().get_nodes_in_group("npcs"):
		if npc is NpcController and npc.npc_id == "npc_nara":
			npc.talk_requested.connect(_consult)
	_load_cell(Vector2i.ZERO, self)


func _consult(_npc: NpcController) -> void:
	consulted = true
	changed.emit()


func _cell_id(k: Vector2i) -> String:
	return "%d,%d" % [k.x,k.y]


func _changes(k: Vector2i) -> Dictionary:
	var key: String = _cell_id(k)
	if not cells.has(key):
		cells[key] = {"spent":{},"structures":{}}
	return cells[key]


func _load_cell(k: Vector2i, tile: Node3D) -> void:
	var root := Node3D.new()
	root.name = "FieldSites"
	tile.add_child(root)
	active[k] = root
	if k == Vector2i.ZERO:
		for item: String in SITES:
			for i: int in SITES[item].size():
				_site(k,item,i,SITES[item][i])
	elif maxi(absi(k.x),absi(k.y)) <= 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = WorldAtlas.SEED + k.x*31 + k.y
		for i: int in 34:
			var p: Vector2 = WorldAtlas.ORIGIN + Vector2(k)*210 + Vector2(rng.randf_range(5,205),rng.randf_range(5,205))
			var h: float = WorldAtlas.sample(p)
			var item: String = "flint" if h>11 else ("seed" if h<2 else "timber")
			if not queued_sites.has(k):
				queued_sites[k] = []
			queued_sites[k].append([item,i,p])
	var saved: Dictionary = cells.get(_cell_id(k),{})
	for id: String in saved.get("structures",{}):
		_show_station(k,id,saved.structures[id])


func _retire(k: Vector2i) -> void:
	queued_sites.erase(k)
	active.erase(k)
	for index: Dictionary in [deposits,stations]:
		for id: String in index.keys():
			if index[id].cell == k:
				index.erase(id)


func _surface(p: Vector2, core: bool) -> float:
	# Interpolate on the same diagonal as the collision mesh.
	var step: float = WorldAtlas.SIZE / (float(world.TERRAIN_SUBDIV) if core else 32.0)
	var q: Vector2 = (p-WorldAtlas.ORIGIN)/step
	var a: Vector2 = WorldAtlas.ORIGIN + q.floor()*step
	var f: Vector2 = q-q.floor()
	var b: Vector2 = a + (Vector2.RIGHT if f.x>f.y else Vector2.DOWN)*step
	var c: Vector2 = a + Vector2.ONE*step
	var weights := Vector3(1-maxf(f.x,f.y),absf(f.x-f.y),minf(f.x,f.y))
	if core:
		return weights.dot(Vector3(world._terrain_height(a.x,a.y),world._terrain_height(b.x,b.y),world._terrain_height(c.x,c.y)))
	return weights.dot(Vector3(WorldAtlas.sample(a),WorldAtlas.sample(b),WorldAtlas.sample(c)))


func _site(k: Vector2i,item: String,i: int,p: Vector2) -> void:
	var id: String = _cell_id(k)+"/"+item+str(i)
	var def: ItemDef = ItemDatabase.get_item(item)
	var y: float = _surface(p,k==Vector2i.ZERO)
	var node := Node3D.new()
	node.position = Vector3(p.x,y,p.y)
	if item=="water_murky":
		node.position.y = world.WATER_Y
		var bank: PackedScene = preload("res://assets/models/exposed_roots.glb")
		var roots: Node3D = bank.instantiate()
		roots.scale = Vector3.ONE*0.34
		node.add_child(roots)
	else:
		var scene: PackedScene = load(def.scene_path)
		var art: Node3D = scene.instantiate()
		art.scale = Vector3.ONE * float({"timber":0.5,"flint":0.38,"clay":0.36,"seed":0.81,"reed":1.2}[item])
		art.rotation.y = i*2.1
		if item=="clay":
			for child: Node in art.find_children("*","MeshInstance3D",true,false):
				(child as MeshInstance3D).material_override = FieldModels.material(FieldModels.ROCK,Color("ca7957"))
		node.add_child(art)
	active[k].add_child(node)
	var inter: Interactable = _target(node,"[E] Gather "+def.display_name,0.59)
	inter.interacted.connect(func(_actor: Node3D) -> void: gather(id))
	deposits[id] = {"cell":k,"item":item,"node":node,"target":inter}
	_refresh_deposit(id)


func _target(node: Node3D, text: String, radius: float) -> Interactable:
	var inter := Interactable.new()
	inter.prompt_text = text
	var shape := SphereShape3D.new()
	shape.radius = radius
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = radius*0.62
	inter.add_child(col)
	node.add_child(inter)
	return inter


func _refresh_deposit(id: String) -> void:
	var site: Dictionary = deposits[id]
	var record: Dictionary = cells.get(_cell_id(site.cell),{})
	var available: float = float(record.get("spent",{}).get(id,0))
	var ready: bool = available >= 0 and available <= clock
	if site.node.visible != ready or site.target.enabled != ready:
		site.node.visible = ready
		site.target.enabled = ready
		site.target.collision_layer = 2 if ready else 0


func gather(id: String) -> bool:
	if not deposits.has(id):
		return false
	var site: Dictionary = deposits[id]
	if not site.target.enabled or world.player.global_position.distance_to(site.node.global_position)>4.2:
		return false
	var def: ItemDef = ItemDatabase.get_item(site.item)
	if def.collect_tool!="" and not known.has(def.collect_tool):
		GameState.record_toast("Make a stone edge first · J / Science")
		return false
	var count: int = def.yield_count * (2 if site.item=="timber" and known.has("hatchet") else 1)
	if not inv.exchange({},{def.id:count}):
		GameState.record_toast("Pack full. Make space before gathering.")
		return false
	_changes(site.cell).spent[id] = clock+def.regeneration if def.regeneration>0 else -1
	_refresh_deposit(id)
	GameState.record_toast("+%d %s  ·  J / Science" % [count,def.display_name])
	changed.emit()
	return true


func nearest(kind: String, radius: float = 4.5) -> String:
	var result: String = ""
	for id: String in stations:
		var s: Dictionary = stations[id]
		if s.data.kind == kind:
			var dist: float = s.node.global_position.distance_to(world.player.global_position)
			if dist < radius:
				result = id
				radius = dist
	return result


func describe_items(items: Dictionary) -> String:
	var lines := PackedStringArray()
	for id: String in items:
		var def: ItemDef = ItemDatabase.get_item(id)
		lines.append("%s  %d / %d" % [def.display_name,inv.get_count(id),int(items[id])])
	return "    ·    ".join(lines)


func missing(d: Discovery) -> String:
	if known.has(d.id) and (d.id in ["edge","hatchet","clay_test","echo","cistern"]):
		return "Recorded in the field journal."
	for req: String in d.requires:
		if not known.has(req):
			return "First prove " + book[req].title
	if d.station=="haven":
		if not consulted or not GameState.discovered_locations.has("loc_haven"):
			return "Enter Haven and speak with Nara."
		if world.player.global_position.distance_to(HAVEN)<2.25:
			return "Step back from the water house site."
		if world.player.global_position.distance_to(HAVEN)>8:
			return "Return to Haven, east of the relay."
	elif d.station=="echo":
		if not GameState.get_flag("echo_relay_01_solved",false):
			return "Pulse Q at the relay beyond the crossing."
	elif d.station!="":
		var id: String = nearest(d.station)
		if id=="":
			return "Stand within 4.5 m of "+book[d.station].title
		if stations[id].data.has("job"):
			return "Station occupied. Collect the batch when ready."
	if d.id=="treat" and not inv.has_item("jar"):
		return "Bring a fired jar. It will be retained."
	for item: String in d.inputs:
		if not inv.has_item(item,int(d.inputs[item])):
			return "Gather or make "+ItemDatabase.get_item(item).display_name
	return ""


func attempt(id: String, answer: int = -1) -> String:
	var d: Discovery = book[id]
	var reason: String = missing(d)
	if reason!="":
		return reason
	if not d.options.is_empty() and answer!=d.answer:
		trials[id] = int(trials.get(id,0))+1
		return d.retry
	if d.building:
		placement.begin(id)
		preview_started.emit()
		return "Choose a site."
	if not inv.exchange(d.inputs,{} if d.duration>0 else d.outputs):
		return "No space for this batch. Nothing consumed."
	if d.duration>0:
		var key: String = nearest(d.station)
		var record: Dictionary = stations[key].data
		record.job = id
		record.finish = clock+d.duration
		_redraw(key)
		changed.emit()
		return "Batch started. Collect at "+book[d.station].title+" in %d s." % int(d.duration)
	if id=="cistern":
		install(id,HAVEN,-0.72)
		GameState.set_flag("haven_water_house",true)
	else:
		known[id] = true
	changed.emit()
	return d.title+"  /  "+d.effect


func install(kind: String, pos: Vector3, yaw: float) -> void:
	var k: Vector2i = WorldAtlas.cell(pos)
	serial += 1
	var id: String = _cell_id(k)+"/build"+str(serial)
	var record: Dictionary = {"kind":kind,"xyz":[pos.x,pos.y,pos.z],"yaw":yaw}
	_changes(k).structures[id] = record
	_show_station(k,id,record)
	known[kind] = true
	changed.emit()


func _show_station(k: Vector2i,id: String,record: Dictionary) -> void:
	var node := Node3D.new()
	node.position = Vector3(record.xyz[0],record.xyz[1],record.xyz[2])
	node.rotation.y = record.yaw
	active[k].add_child(node)
	var inter: Interactable = _target(node,"",1.25 if record.kind in ["shelter","cistern"] else 0.85)
	inter.interacted.connect(func(_actor: Node3D) -> void: use_station(id))
	var body := StaticBody3D.new()
	node.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = FieldPlacement.size_for(record.kind)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = shape.size.y*0.5
	if record.kind=="shelter":
		shape.size = Vector3(2.4,1.6,0.84)
		col.position = Vector3(0,0.8,-0.63)
	body.add_child(col)
	stations[id] = {"node":node,"cell":k,"target":inter,"data":record,"stage":-1}
	_redraw(id)


func _redraw(id: String) -> void:
	var s: Dictionary = stations[id]
	var record: Dictionary = s.data
	var stage: int = 0
	var action: String = "Study"
	if record.has("job"):
		var left: float = float(record.finish)-clock
		stage = 1 if left>0 else 2
		action = "Batch · %d s" % ceili(left) if left>0 else "Collect"
	elif record.kind=="cistern":
		action = "Draw purified water"
	s.target.prompt_text = "[E] "+action+" / "+book[record.kind].title
	if s.stage!=stage:
		if s.has("art"):
			s.art.queue_free()
		s.stage = stage
		s.art = FieldModels.build(record.kind,stage)
		s.node.add_child(s.art)


func use_station(id: String) -> bool:
	if not stations.has(id):
		return false
	var s: Dictionary = stations[id]
	if world.player.global_position.distance_to(s.node.global_position)>4.5:
		return false
	var record: Dictionary = s.data
	if record.kind=="cistern":
		if float(record.get("next",0))>clock:
			GameState.record_toast("Reservoir refilling · %d s" % ceili(record.next-clock))
			return false
		if not inv.exchange({},{"water_purified":1}):
			GameState.record_toast("Pack full")
			return false
		record.next = clock+75
		GameState.record_toast("Haven water house · +1 purified water")
	elif record.has("job") and clock>=float(record.finish):
		var d: Discovery = book[record.job]
		if not inv.exchange({},d.outputs):
			GameState.record_toast("Pack full. Batch held at station.")
			return false
		known[d.id] = true
		record.erase("job")
		record.erase("finish")
		_redraw(id)
		GameState.record_toast("Collected · "+d.title)
	else:
		GameState.record_toast(s.target.prompt_text+"  ·  J / Science   ·   X dismantle")
		return false
	changed.emit()
	return true


func dismantle(id: String) -> bool:
	if not stations.has(id):
		return false
	var s: Dictionary = stations[id]
	if s.data.kind=="cistern" or s.data.has("job") or nearest(s.data.kind)!=id:
		return false
	var refund: Dictionary = {}
	for item: String in book[s.data.kind].inputs:
		refund[item] = ceili(float(book[s.data.kind].inputs[item])*0.5)
	if not inv.exchange({},refund):
		return false
	_changes(s.cell).structures.erase(id)
	s.node.queue_free()
	stations.erase(id)
	changed.emit()
	return true


func _spawn_pending() -> void:
	var start: int = Time.get_ticks_usec()
	for k: Vector2i in queued_sites.keys():
		var queue: Array = queued_sites[k]
		while not queue.is_empty():
			var slot: Array = queue.pop_back()
			_site(k,slot[0],slot[1],slot[2])
			var elapsed: int = Time.get_ticks_usec()-start
			peak_spawn_us = maxi(peak_spawn_us,elapsed)
			if elapsed>=1000:
				return
		queued_sites.erase(k)


func _process(dt: float) -> void:
	if not queued_sites.is_empty():
		_spawn_pending()
	clock += dt
	tick += dt
	if tick < 0.5:
		return
	tick = 0
	for id: String in deposits:
		if not deposits[id].target.enabled:
			_refresh_deposit(id)
	for id: String in stations:
		if stations[id].data.has("job"):
			_redraw(id)


func serialize() -> Dictionary:
	return {"seed":WorldAtlas.SEED,"generator":1,"known":known,"trials":trials,"cells":cells,"clock":clock,"serial":serial,"consulted":consulted}.duplicate(true)


func restore(data: Dictionary) -> void:
	placement.cancel()
	known = data.get("known",{}).duplicate(true)
	trials = data.get("trials",{}).duplicate(true)
	cells = data.get("cells",{}).duplicate(true)
	clock = float(data.get("clock",0))
	serial = int(data.get("serial",0))
	consulted = bool(data.get("consulted",false))
	for k: Vector2i in active.keys():
		var old: Node3D = active[k]
		var parent: Node3D = old.get_parent()
		parent.remove_child(old)
		old.queue_free()
		_retire(k)
		_load_cell(k,parent)
	changed.emit()
