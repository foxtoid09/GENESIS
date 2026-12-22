class_name DialogueData
extends RefCounted
## Authored branching dialogue trees for Haven NPCs (Elias, Lyra, Silas, Nara).


static func get_tree_for(npc_id: String) -> Dictionary:
	match npc_id:
		"npc_elias":
			return _elias_tree()
		"npc_lyra":
			return _lyra_tree()
		"npc_silas":
			return _silas_tree()
		"npc_nara":
			return _nara_tree()
	return {}


static func haven_tree(id: String) -> Dictionary:
	var mira: bool = id == "mira"
	var offer: String = "I'm Mira. I know these plants. Let me keep us fed." if mira else "Kael. I used to frame houses. Give me some timber and I'll build us a rack."
	var answers: Array[Dictionary] = [
		{"label": "Mineral water freed me. I warmed it with tree resin for you.", "next": "water"},
		{"label": "You were stone. I only had enough to bring one person back.", "next": "alone"},
	]
	return {"nodes": {
		"start": {"text": "That oak was a sapling yesterday. How long has it been?", "choices": [
			{"label": "Centuries, I think. The forest grew over everything.", "next": "years"},
			{"label": "I don't know. I only just woke up myself.", "next": "recent"},
		]},
		"years": {"text": "Centuries... All those people. How did we survive?", "choices": answers},
		"recent": {"text": "Your hands are shaking too. What did you do to wake me?", "choices": answers},
		"water": {"text": "I can still smell the resin. We should remember that tree.", "choices": [{"label": "We can search for more together.", "next": "camp"}]},
		"alone": {"text": "Then someone else is still waiting. We can't forget them.", "choices": [{"label": "We won't. First we need a safe place.", "next": "camp"}]},
		"camp": {"text": offer, "choices": [{"label": "Let's make a home here. We'll call it Haven.", "next": ""}]},
	}}


static func _elias_tree() -> Dictionary:
	return {
		"root": "start",
		"nodes": {
			"start": {
				"text": "Hold right there, traveler. Been a long time since anyone walked out of the western sector wearing intact Genesis vault plating.",
				"choices": [
					{"label": "I awakened in Containment Sector 04. Who runs Haven?", "next": "about_haven", "rel": 5},
					{"label": "I found this Cipher Core near the old relay ruins.", "next": "cipher_reply", "req_item": "echo_cipher_core", "rel": 10},
					{"label": "What is happening to the Ring Tower in the north?", "next": "about_halo"},
					{"label": "Just passing through.", "next": ""},
				],
			},
			"about_haven": {
				"text": "I'm Elias. We keep Haven standing against the Striders and Sentinel patrols. Rest by the campfire, talk to Silas at the workshop, and see Lyra before heading north.",
				"choices": [{"label": "Understood.", "next": "start"}],
			},
			"cipher_reply": {
				"text": "A live relay cipher... Listen carefully. Our scouts spotted lights powering up inside the northern Halo Observation Station. If Sector 04 is tied to that station, you need to inspect its terminal—before the Sentinel grid sweeps our valley.",
				"choices": [{"label": "I'll investigate the Halo Observation Station.", "next": ""}],
			},
			"about_halo": {
				"text": "We avoid the Halo. Every few nights the ring groans and pulses blue light across the fog. Lyra's obsessed with mapping it.",
				"choices": [{"label": "I'll speak with her.", "next": ""}],
			},
		},
	}


static func _lyra_tree() -> Dictionary:
	return {
		"root": "start",
		"nodes": {
			"start": {
				"text": "Wait—look at the resonance frequency on your suit cuff! Did the relay monolith react to you out in the clearing?",
				"choices": [
					{"label": "Yes. An Echo reconstruction triggered near the ruins.", "next": "echo_talk", "rel": 8},
					{"label": "What can you tell me about the Halo?", "next": "halo_lore"},
					{"label": "Leave.", "next": ""},
				],
			},
			"echo_talk": {
				"text": "Incredible. Those Archivists didn't build Vault 04 as a prison—it was part of the Project Genesis biosphere network! The Echoes are residual telemetry left in its alloy.",
				"choices": [{"label": "What does that mean for the Halo?", "next": "halo_lore"}],
			},
			"halo_lore": {
				"text": "That ring-shaped megastructure is The Halo—the central atmospheric & genetic stabilizer. For decades it stood silent. Lately its lower conduits have begun humming again. Check the northern Observation Station overlooks if you want answers.",
				"choices": [{"label": "Thank you, Lyra.", "next": ""}],
			},
		},
	}


static func _silas_tree() -> Dictionary:
	return {
		"root": "start",
		"nodes": {
			"start": {
				"text": "Watch your boots around the generator cables. My name's Silas. If it's steel, wire, or shells, I keep Haven running—and I trade fair.",
				"choices": [
					{"label": "[TRADE] Show me what supplies and weapons you have.", "next": "", "open_trade": true},
					{"label": "Any tips for surviving the Overgrowth?", "next": "tips"},
					{"label": "See you around.", "next": ""},
				],
			},
			"tips": {
				"text": "Two rules: Shock Batons scramble Sentinel Drone optics cold, and you'll want my workbench nearby before pressing 9mm or 12G shells. There's also an Industrial Scattergun cache I've got for sale if you brought spare fragments.",
				"choices": [{"label": "[TRADE] Let's trade.", "next": "", "open_trade": true}, {"label": "Thanks.", "next": ""}],
			},
		},
	}


static func _nara_tree() -> Dictionary:
	return {
		"root": "start",
		"nodes": {
			"start": {
				"text": "Easy now—your vitals look stable, though your suit shows heavy age weathering. I'm Nara. Our water stores fill with ash. Can you adapt the relay's covered vessels? Bring your design to Haven through [J] Science.",
				"choices": [
					{"label": "I can help gather Bio-Synthetic Samples if you need research.", "next": "bio_quest", "start_quest": "q_side_nara", "rel": 5},
					{"label": "I brought your Bio-Synthetic Samples.", "next": "bio_turnin", "req_item": "bio_sample", "rel": 12},
					{"label": "[TRADE] I need medical supplies.", "next": "", "open_trade": true},
					{"label": "Stay safe, Nara.", "next": ""},
				],
			},
			"bio_quest": {
				"text": "Two fresh Bio-Synthetic Samples from Striders or forest spore growths would help me synthesize better field injectors. Take care near the northern hills.",
				"choices": [{"label": "I'll bring them back.", "next": ""}],
			},
			"bio_turnin": {
				"text": "Remarkable cellular persistence... even after three centuries, Genesis proteins resist decay. Here—take these injectors and stay hydrated.",
				"choices": [{"label": "Glad to help.", "next": ""}],
			},
		},
	}
