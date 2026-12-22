class_name SciencePanel
extends HBoxContainer

var lab: FieldLab
var list := ItemList.new()
var details := RichTextLabel.new()
var actions := HBoxContainer.new()
var feedback := Label.new()
var title := Label.new()
var progress := Label.new()
var selected: String = "edge"
var ids: Array[String] = []


func setup(source: FieldLab) -> void:
	lab = source
	add_theme_constant_override("separation",24)
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 284
	add_child(rail)
	rail.add_child(progress)
	progress.add_theme_font_override("font",GenesisTheme.get_font_mono())
	progress.add_theme_font_size_override("font_size",16)
	progress.modulate = Color("79c9b5")
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_font_size_override("font_size",18)
	list.add_theme_constant_override("v_separation",9)
	rail.add_child(list)
	ids.assign(lab.book.keys())
	ids.push_front("guide")
	for id: String in ids:
		list.add_item(id)
	list.item_selected.connect(func(index: int) -> void:
		selected = ids[index]
		feedback.text = ""
		refresh()
	)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation",10)
	add_child(right)
	title.add_theme_font_override("font",GenesisTheme.get_font_display())
	title.add_theme_font_size_override("font_size",30)
	right.add_child(title)
	details.bbcode_enabled = true
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.add_theme_font_size_override("normal_font_size",19)
	details.add_theme_constant_override("line_separation",4)
	right.add_child(details)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.modulate = Color("d6a35c")
	feedback.custom_minimum_size.y = 48
	right.add_child(feedback)
	right.add_child(actions)
	lab.changed.connect(refresh)
	refresh()


func route(item: String) -> String:
	var distance: float = INF
	var offset := Vector3.ZERO
	for site: Dictionary in lab.deposits.values():
		if site.item!=item or not site.target.enabled:
			continue
		var delta: Vector3 = site.node.global_position - lab.world.player.global_position
		if delta.length()<distance:
			offset = delta
			distance = delta.length()
	if is_inf(distance):
		return "Search farther or revisit a renewed site"
	var bearing: float = atan2(offset.x,-offset.z)
	var names: Array[String] = ["N","NE","E","SE","S","SW","W","NW"]
	var turn: float = wrapf(bearing+lab.world.player.rotation.y,-PI,PI)
	var facing: String = "ahead" if absf(turn)<0.22 else "%d° %s" % [roundi(absf(rad_to_deg(turn))),"right" if turn>0 else "left"]
	return "%d m %s · %s" % [roundi(distance),names[posmod(roundi(bearing*4/PI),8)],facing]


func refresh() -> void:
	if not lab or not lab.world:
		return
	progress.text = "AGE I    %02d / %02d" % [lab.known.size(),lab.book.size()]
	for i: int in ids.size():
		var key: String = ids[i]
		var done: bool = lab.known.has(key)
		if key=="guide":
			list.set_item_text(i,"  Field guide & stations")
		else:
			var ready: bool = lab.missing(lab.book[key])==""
			list.set_item_text(i,("  +  " if done else ("  >  " if ready else "  ·  "))+lab.book[key].title)
			list.set_item_custom_fg_color(i,Color("79c9b5") if done else (Color("e7c28c") if ready else Color("c0c9c1")))
	list.select(ids.find(selected))
	for child: Node in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	if selected=="guide":
		title.text = "Field guide"
		var guide: String = "Haven needs a reliable water supply. Ask Nara about the jars.\nStart with a stone edge and twisted cord. Look at a sample and press E.\n+ Proven     > Ready     · Missing requirements\n"
		for id: String in FieldLab.SITES:
			var def: ItemDef = ItemDatabase.get_item(id)
			guide += "\n[color=#79c9b5]%s[/color]   %s\n%s   ·   %s\n" % [def.display_name,route(id),def.source,"Renews in %d s"%int(def.regeneration) if def.regeneration>0 else "Finite deposit"]
		guide += "\n[b]WORK SITES[/b]   ·   X to recover materials at an idle structure\n"
		for s: Dictionary in lab.stations.values():
			guide += "%s   %d m\n" % [s.target.prompt_text,roundi(lab.world.player.global_position.distance_to(s.node.global_position))]
		details.text = guide
		return
	var d: Discovery = lab.book[selected]
	title.text = d.title
	var text: String = "[color=#79c9b5]"+d.category.to_upper()+"    /    "+("PROVEN" if lab.known.has(selected) else "FIELD STUDY")+"[/color]\n\n"+d.principle+"\n\n"
	if not d.requires.is_empty():
		var parents := PackedStringArray()
		for req: String in d.requires:
			parents.append("[color=%s]%s[/color]" % ["#79c9b5" if lab.known.has(req) else "#d6a35c",lab.book[req].title])
		text += "[b]Requires[/b]    "+"  +  ".join(parents)+"\n"
	if d.station!="":
		text += "[b]Site[/b]    "+(str(lab.book[d.station].title) if lab.book.has(d.station) else d.station.capitalize())+"\n"
	if not d.inputs.is_empty():
		text += "[b]Pack[/b]    "+lab.describe_items(d.inputs)+"\n"
	for item: String in d.inputs:
		if FieldLab.SITES.has(item) and not lab.inv.has_item(item,d.inputs[item]):
			text += "[color=#b1bcb4]%s   ·   %s[/color]\n" % [ItemDatabase.get_item(item).source,route(item)]
	if selected=="echo" and GameState.get_flag("echo_relay_01_solved",false):
		text += "A   full / ash      B   full / clean      C   empty / clean\n"
	text += "\n"+d.effect+"\n"
	var next := PackedStringArray()
	for child: Discovery in lab.book.values():
		if child.requires.has(selected):
			next.append(child.title)
	if not next.is_empty():
		text += "\n[color=#79c9b5]Enables    "+"   ·   ".join(next)+"[/color]"
	details.text = text
	var why: String = lab.missing(d)
	feedback.text = why
	var labels: PackedStringArray = d.options
	if labels.is_empty():
		labels = PackedStringArray(["PLACE STRUCTURE" if d.building else ("START BATCH" if d.duration>0 else ("INSTALL AT HAVEN" if selected=="cistern" else "MAKE"))])
	for i: int in labels.size():
		var button := Button.new()
		button.text = labels[i]
		button.custom_minimum_size = Vector2(125,44)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = why!=""
		button.pressed.connect(_choose.bind(i))
		actions.add_child(button)


func _choose(i: int) -> void:
	var message: String = lab.attempt(selected,i)
	refresh()
	feedback.text = message
	GenesisTheme.play_ui_sfx(get_tree(),"select")
