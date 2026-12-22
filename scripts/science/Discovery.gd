class_name Discovery
extends Resource
## One experiment or invention. Prerequisite IDs refer to other records.

@export var id: String
@export var title: String
@export var category: String
@export_multiline var principle: String
@export var requires: PackedStringArray
@export var inputs: Dictionary
@export var outputs: Dictionary
@export var station: String
@export var effect: String
@export var options: PackedStringArray
@export var answer: int
@export var retry: String
@export var building: bool
@export var duration: float


static func catalogue() -> Dictionary:
	var book: Dictionary = {}
	var add: Callable = func(key: String, label: String, field: String, note: String, parents: String, cost: Dictionary, result: Dictionary, site: String, benefit: String, place: bool = false, seconds: float = 0.0) -> void:
		var d := Discovery.new()
		d.id = key
		d.title = label
		d.category = field
		d.principle = note
		d.requires = parents.split(" ", false)
		d.inputs = cost
		d.outputs = result
		d.station = site
		d.effect = benefit
		d.building = place
		d.duration = seconds
		book[key] = d
	add.call("edge","Stone edge","Physics","The same force on a smaller contact area produces greater pressure. Which edge parts a stem more easily?", "", {"flint":2}, {}, "", "Keep a cutting edge in your field kit. Unlocks hafting and seed collection.")
	add.call("twine","Twisted cord","Mechanics","Friction lets overlapping fibres transfer a load. Which sample will hold together under tension?", "", {"reed":2}, {"cord":3}, "", "Make three lengths of cord.")
	add.call("hatchet","Hafted axe","Mechanics","A handle gives the edge a longer path to accelerate through a swing. Bind the head to a straight branch.", "edge twine", {"timber":1,"cord":1}, {}, "", "Retain the axe. Fallen wood now yields twice as much.")
	add.call("split","Split rails","Materials","Wood separates more readily along its grain. Split a trunk down its length and keep the offcuts.", "hatchet", {"timber":2}, {"rail":4,"kindling":2}, "", "Four rails and two bundles of kindling.")
	add.call("shelter","Ridge shelter","Structures","A triangular frame resists racking. A sloping roof sheds rain away from the work surface.", "split", {"rail":3,"cord":2}, {}, "", "Build a dry workbench for pottery and weaving.",true)
	add.call("fire","Stone hearth","Thermal science","Stone stores heat and releases it gradually. Start a contained fire using kindling from the split rails.", "split", {"flint":3,"kindling":1}, {}, "", "Build a hearth for cooking and simulated treatment.",true)
	add.call("clay_test","Sediment test","Geology","A wet sample keeps a thumbprint. Another sample falls apart into grains. Which sample can hold a curved wall?", "", {"clay":1}, {}, "", "Identify mouldable bank clay.")
	add.call("form","Coiled vessel","Materials","Joined coils form a hollow vessel. Let the damp shape dry on a firm work surface.", "clay_test shelter", {"clay":2}, {"greenware":2}, "shelter", "Shape two unfired vessels.")
	add.call("echo","The missing seal","Archaeology","Reconstruct relay 04 with Q near the monolith. Read the three vessel records in the Echo transcript. Which trial both held water and excluded falling ash?", "", {}, {}, "echo", "Recover the Archivists’ covered storage design.")
	add.call("kiln","Draft kiln","Thermal science","A chamber retains heat and limits rapid changes in temperature. Build a lined chamber near a hearth.", "clay_test fire", {"clay":3,"flint":3}, {},"fire","Build a pottery kiln.",true)
	add.call("ceramic","Fired pottery","Materials","Heat changes dried clay into a hard ceramic. Some ceramics remain porous. Collect the finished batch at the kiln.", "kiln form", {"greenware":2,"kindling":1}, {"jar":2}, "kiln", "Fire two vessels. Interact with the kiln to collect.",false,18)
	add.call("treat","Water treatment","Public health","Clear water can still carry hazards. The suit runs a fictional treatment and verification cycle and rejects unsafe batches.", "ceramic fire", {"water_murky":2,"kindling":1}, {"water_purified":2}, "fire", "Use a fired vessel to produce two verified drinks. Keep the vessel.")
	add.call("plot","Raised bed","Agriculture","Loosened soil gives roots room to grow. A raised bed drains more readily than a waterlogged bank.", "split", {"rail":2,"reed":2}, {}, "", "Build a planting bed on gentle ground.",true)
	add.call("sow","First sowing","Agriculture","Seeds need moisture and oxygen. Sow into a drained bed, then collect the crop when the leaves fill out.", "plot edge", {"seed":1,"water_murky":1}, {"grain":3,"seed":2}, "plot","Grow grain and recover seed. Harvest at the bed.",false,45)
	add.call("weave","Woven lid","Mechanics","Interlacing strands in two directions spreads tension across a cover. The lid keeps debris out of stored supplies.", "twine shelter", {"reed":2,"cord":1}, {"lid":2}, "shelter","Weave two fitted covers.")
	add.call("preserve","Dry stores","Agriculture","Reducing moisture slows spoilage. Store the dried crop under a cover to keep debris out.", "sow weave fire", {"grain":2,"lid":1}, {"ration_pack":2}, "fire", "Pack two trail rations.")
	add.call("cistern","Haven water house","Public health","Nara wants a protected supply. Bring a demonstration batch, covered jars and a timber frame to the settlement.", "echo treat weave preserve", {"water_purified":1,"jar":1,"rail":2,"lid":1}, {}, "haven","Install a shared water house. Draw a replenishing drink there.")
	var tests: Dictionary = {
		"edge":[["Broad face","Thin edge"],1,"The broad face spreads the load. Compare the contact areas."],
		"twine":[["Twist the bundle","Lay fibres side by side"],0,"Loose parallel fibres slide apart. Look for contact between strands."],
		"clay_test":[["Crumbly grains","Thumbprint sample"],1,"Loose grains cannot hold the wall of a pot."],
		"echo":[["Trial A","Trial B","Trial C"],1,"Compare both columns. A full jar can still have ash in it."],
	}
	for key: String in tests:
		var row: Discovery = book[key]
		row.options = PackedStringArray(tests[key][0])
		row.answer = tests[key][1]
		row.retry = tests[key][2]
	return book
