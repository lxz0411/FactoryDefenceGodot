extends "res://ui/hud/inspection/panel.gd"


func refresh(g, b):
	for node in [$Sight, $Located]:
		node.visible = b.type == "beacon"
	for node in [$Reach, $Drone, $Healing]:
		node.visible = b.type == "repair"
	var mounted = b.type == "repair" and b.has("wall")
	$Mount.visible = mounted
	$Unmount.visible = mounted
	var depot = b.type == "depot" and D.standing(b)
	$Designation.visible = depot
	$Cargo.visible = depot
	$Warning.visible = depot
	$Buffer.visible = depot and b.get("cargo") != null
	$Storage.visible = $Buffer.visible
	if depot:
		var cargo = b.get("cargo")
		$Designation.text = "当前储存 · " + D.data.stock[cargo].name if cargo else "选择扩容物资"
		for card in $Cargo.get_children():
			var key = card.get_meta("cargo")
			var bonus = D.expand(D.data.depotSpace[key] * b.get("legacyBins", 1), g.core_level)
			card.get_node("Bonus").text = "+" + str(bonus)
			option(card, key == cargo, D.data.stock[key].color)
			if key == cargo:
				value($Buffer, bonus)
		if cargo:
			$Storage/Title.text = D.data.stock[cargo].name + "库存"
			value($Storage, "%d / %d" % [floori(g.stock[cargo]), g.cap[cargo]])
	elif b.type == "beacon":
		value($Sight, Read.number(D.reach(b)) + " 格")
		value($Located, "%d / %d" % [g.known.size(), g.nests.size()])
	elif b.type == "repair":
		value($Reach, Read.number(D.reach(b)) + " 格")
		value($Drone, "%d / 3" % b.get("drones", []).size())
		value($Healing, "%d 生命 / 秒" % D.drone_heal(g.core_level))
		if mounted:
			value($Mount, "%d / %d" % [b.wall.hp, b.wall.maxHp])
