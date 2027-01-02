-- Costruisce con blocchi semplici i moduli del Vuoto Arcobaleno, sempre uguali a ogni lancio:
--   lune run scripts/costruisci-arcobaleno
-- Scrive src/ReplicatedStorage/Assets/ZoneModules/RainbowVoid<NN>.rbxm e la versione semplificata
-- Assets/MapLOD/RainbowVoid.rbxm. Solo forme geometriche sospese nel bianco: da 01 a 08 si ripetono, da 09
-- a 12 tutto si scompone mentre la strada si dissolve, 13 è il monumento. In Assets/ZoneHorizons vanno lo
-- sfondo lontano, RainbowVoidFar<NN>, e il traguardo che si vede da tutta la zona, RainbowVoidGoal; in
-- Assets/ZoneAttractions/RainbowVoid la balena che salta la strada. I
-- modelli di Vector arrivano da prepara-zona: finché mancano il loro posto resta vuoto. Misure: AGENTS.md.

local roblox = require("@lune/roblox")

local blocks = require("./blocchi-zona")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local addPart, addBlob, addPole = blocks.addPart, blocks.addBlob, blocks.addPole
local addMovingGroup, setMotion = blocks.addMovingGroup, blocks.setMotion
local random = blocks.random

local ZONE_ID = "RainbowVoid"
local FOLDER = "src/ReplicatedStorage/Assets"
local LENGTH = 300
local MODULE_COUNT = 134
-- Distanze dal centro della strada.
local WALK_START, WALK_WIDTH = 41, 20
local FRONT, MIDDLE = 86, 205

local RAINBOW = { "#FF5A6A", "#FF9F3F", "#FFD84A", "#5AE08A", "#4AD8E8", "#5A9BFF", "#C87AFF" }
local PASTEL = { "#FFC9D0", "#FFE0BD", "#FFF2BF", "#C9F5DA", "#C6F2F8", "#CBDFFF", "#E8CFFF" }
local WHITE = "#FFFFFF"

local function getColor(list, index)
	return list[(index - 1) % #list + 1]
end

local function rotate(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Cubo in equilibrio su uno spigolo, che gira su sé stesso, con il nucleo luminoso che spunta.
local function addGem(parent, x, y, z, size, index)
	local pivot = CFrame.new(x, y, z)
	local gem = addMovingGroup(parent, "Gem", "Spin", pivot)
	local frame = pivot * rotate(35.26, 0, 45)
	addPart(gem, "GemBody", Vector3.new(size, size, size), frame, getColor(RAINBOW, index))
	for axis = 1, 3 do
		local long, thin = size * 1.06, size * 0.62
		local bar = Vector3.new(
			if axis == 1 then long else thin,
			if axis == 2 then long else thin,
			if axis == 3 then long else thin
		)
		addPart(gem, "GemCore", bar, frame, WHITE, true)
	end
end

-- Arcobaleno in piedi, visto di fronte da chi arriva: sette fasce, ognuna di pochi tratti dritti.
local function addRainbowArch(parent, x, z, radius, turn, y, segmentCount)
	local origin = CFrame.new(x, y or 0, z) * rotate(0, turn, 0)
	local segments = segmentCount or 8
	local thickness = radius * 0.075
	for band, colorHex in RAINBOW do
		local bandRadius = radius - (band - 0.5) * thickness
		local length = 2 * (bandRadius + thickness / 2) * math.tan(math.pi / segments / 2)
		for segment = 1, segments do
			addPart(
				parent,
				"ArchBand",
				Vector3.new(thickness, length, thickness * 1.6),
				origin
					* rotate(0, 0, (segment - 0.5) * 180 / segments)
					* CFrame.new(bandRadius, 0, 0),
				colorHex
			)
		end
	end
end

-- Prisma triangolare in piedi: due cunei schiena contro schiena, con una lama di luce in mezzo.
local function addPrism(parent, x, y, z, width, height, turn, index, motion)
	local pivot = CFrame.new(x, y, z) * rotate(0, turn, 0)
	local prism = addMovingGroup(parent, "Prism", motion or "Bob", pivot)
	for side = -1, 1, 2 do
		addPart(
			prism,
			"PrismHalf",
			Vector3.new(width * 0.4, height, width / 2),
			pivot * rotate(0, side * 90, 0) * CFrame.new(0, height / 2, -width / 4),
			getColor(RAINBOW, if side > 0 then index else index + 1),
			false,
			"WedgePart"
		)
	end
	addPart(
		prism,
		"PrismLight",
		Vector3.new(width * 0.05, height * 1.04, width * 0.46),
		pivot * CFrame.new(0, height * 0.52, 0),
		WHITE,
		true
	)
end

-- Scala che sale nel vuoto, senza arrivare da nessuna parte.
local function addStairs(parent, x, z, direction, count, rise)
	for step = 1, count do
		addPart(
			parent,
			"Stair",
			Vector3.new(34, 5, 13),
			CFrame.new(x + step * 1.5 * direction, step * rise, z - step * 12),
			getColor(RAINBOW, step)
		)
	end
	addBlob(
		parent,
		"StairOrb",
		Vector3.new(16, 16, 16),
		CFrame.new(x + count * 1.5 * direction, count * rise + 14, z - count * 12),
		WHITE,
		true
	)
end

-- Torre di forme una sull'altra, come un gioco di costruzioni.
local function addTotem(parent, x, z, scale, index)
	local base = CFrame.new(x, 0, z)
	local unit = 15 * scale
	local cube = Vector3.new(unit, unit, unit)
	addPart(
		parent,
		"TotemCube",
		cube,
		base * CFrame.new(0, unit * 0.5, 0) * rotate(0, 20, 0),
		getColor(RAINBOW, index)
	)
	addPole(
		parent,
		"TotemDisc",
		unit * 1.3,
		unit * 0.35,
		base * CFrame.new(0, unit * 1.17, 0),
		WHITE
	)
	addBlob(
		parent,
		"TotemBall",
		cube * 1.05,
		base * CFrame.new(0, unit * 1.85, 0),
		getColor(RAINBOW, index + 2)
	)
	addGem(parent, x, unit * 3.1, z, unit * 0.62, index + 4)
end

-- Cornici quadrate una dentro l'altra, girate un po' di più ogni volta: sembrano un tunnel.
local function addFrames(parent, x, y, z, size, count)
	for ring = 1, count do
		local pivot = CFrame.new(x, y, z - ring * 11) * rotate(0, 0, ring * 12)
		local group = addMovingGroup(parent, "Frame", "Roll", pivot, ring / count)
		local length = size - ring * size * 0.09
		for edge = 0, 3 do
			addPart(
				group,
				"FrameEdge",
				Vector3.new(length, 3.4, 3.4),
				pivot * rotate(0, 0, edge * 90) * CFrame.new(0, length / 2 - 1.7, 0),
				getColor(RAINBOW, ring),
				ring % 2 == 0
			)
		end
	end
end

-- Cubi che salgono a spirale attorno a una colonna di luce.
local function addSpiral(parent, x, z, radius, height, count)
	local beam =
		addPole(parent, "LightColumn", 9, height, CFrame.new(x, height / 2, z), WHITE, true)
	beam.Transparency = 0.35
	for step = 1, count do
		local size = radius * (0.5 - 0.2 * step / count)
		addPart(
			parent,
			"SpiralCube",
			Vector3.new(size, size, size),
			CFrame.new(x, height * step / count, z)
				* rotate(0, step * 47, 0)
				* CFrame.new(radius, 0, 0)
				* rotate(step * 20, 0, step * 31),
			getColor(RAINBOW, step)
		)
	end
end

-- Cubi sospesi in ordine, che vanno su e giù a onda.
local function addGrid(parent, x, z, columns, rows, gap, direction)
	for column = 1, columns do
		for row = 1, rows do
			local size = 13 - row * 1.3
			local cube = addPart(
				parent,
				"GridCube",
				Vector3.new(size, size, size),
				CFrame.new(x + direction * row * gap * 0.7, 6 + row * gap * 0.8, z - column * gap),
				getColor(RAINBOW, column + row)
			)
			setMotion(cube, "Bob", (column / columns + row / rows) % 1)
		end
	end
end

-- Anelli sospesi, fatti di tratti dritti, che girano su sé stessi.
local function addRing(parent, x, y, z, radius, index)
	local pivot = CFrame.new(x, y, z)
	local ring = addMovingGroup(parent, "Ring", "Spin", pivot)
	local segments = 12
	local length = 2 * radius * math.tan(math.pi / segments) * 1.06
	for segment = 1, segments do
		addPart(
			ring,
			"RingSegment",
			Vector3.new(radius * 0.16, length, radius * 0.16),
			pivot * rotate(0, 0, segment * 360 / segments) * CFrame.new(radius, 0, 0),
			getColor(RAINBOW, index + math.floor((segment - 1) / 2))
		)
	end
end

-- Il bordo strada è una tastiera di tasti colorati: passandoci sopra si sente la velocità.
local function addKeys(parent, shift)
	local count = 14
	local length = LENGTH / count
	for side = -1, 1, 2 do
		for key = 1, count do
			addPart(
				parent,
				"Key",
				Vector3.new(WALK_WIDTH, 1.2, length - 2.4),
				CFrame.new(side * (WALK_START + WALK_WIDTH / 2), 0.3, -(key - 0.5) * length),
				getColor(RAINBOW, key + shift)
			)
		end
	end
end

-- Forme basse sul bordo strada, tra un oggetto grande e l'altro.
local function addSmallShapes(parent, side, startIndex)
	for index = 1, 5 do
		local z = -LENGTH * (index - 0.5) / 5
		local x = side * (WALK_START + 11)
		local colorHex = getColor(RAINBOW, startIndex + index * 3)
		if index % 2 == 0 then
			local ball =
				addBlob(parent, "SmallBall", Vector3.new(9, 9, 9), CFrame.new(x, 6, z), colorHex)
			setMotion(ball, "Hop", index / 5)
		else
			addPole(parent, "SmallPole", 3, 13, CFrame.new(x, 7, z), WHITE)
			addPart(
				parent,
				"SmallCube",
				Vector3.new(7, 7, 7),
				CFrame.new(x, 16, z) * rotate(0, 45, 0),
				colorHex,
				true
			)
		end
	end
end

-- Un modello di Vector a lato della strada, girato verso chi arriva.
local function addGiant(parent, id, side, x, z)
	blocks.addVectorModel(
		parent,
		ZONE_ID .. id,
		CFrame.new(side * x, 0, z) * rotate(0, 180 - side * 20, 0)
	)
end

-- Per ogni modulo ciò che ha di diverso: il bordo strada lo hanno tutti.
local MODULES = {
	RainbowVoid01 = function(model)
		for side = -1, 1, 2 do
			addRainbowArch(model, side * MIDDLE, -170, 92, side * -18)
			addTotem(model, side * FRONT, -70, 1, 2 + side)
			addPrism(model, side * (FRONT + 4), 4, -240, 38, 50, side * 20, 4 + side)
		end
	end,
	RainbowVoid02 = function(model)
		addStairs(model, -FRONT - 6, -40, -1, 12, 7)
		addSpiral(model, MIDDLE, -160, 38, 170, 16)
		for index = 1, 3 do
			addTotem(model, FRONT, 15 - index * 90, 0.8 + index * 0.12, index * 2)
		end
		addRing(model, -MIDDLE - 30, 110, -210, 62, 1)
	end,
	RainbowVoid03 = function(model)
		addGrid(model, 72, -20, 9, 4, 27, 1)
		addFrames(model, -MIDDLE + 15, 80, -60, 120, 7)
		for index = 1, 3 do
			addGem(model, -FRONT, 24 + index * 5, 10 - index * 85, 21, index * 2)
		end
	end,
	-- Il prisma gigante che scompone la luce.
	RainbowVoid04 = function(model)
		addGiant(model, "Prism", -1, MIDDLE, -150)
		for index = 1, 4 do
			addPrism(model, FRONT, 4, 30 - index * 70, 30, 34 + index * 6, 15, index * 2)
		end
		addRing(model, MIDDLE, 96, -150, 58, 3)
	end,
	RainbowVoid05 = function(model)
		addRainbowArch(model, -MIDDLE + 40, -100, 62, 24)
		addRainbowArch(model, MIDDLE - 40, -200, 62, -24)
	end,
	RainbowVoid06 = function(model)
		addSpiral(model, -MIDDLE, -90, 34, 150, 14)
		addSpiral(model, MIDDLE - 10, -210, 40, 190, 16)
		addStairs(model, FRONT + 4, -20, 1, 10, 6)
		for index = 1, 3 do
			addTotem(model, -FRONT, 5 - index * 88, 1.1 - index * 0.1, index * 3)
		end
	end,
	RainbowVoid07 = function(model)
		addGrid(model, -72, -20, 9, 4, 27, -1)
		addFrames(model, MIDDLE - 15, 84, -130, 130, 7)
		for index = 1, 3 do
			addPrism(model, FRONT, 6, 20 - index * 88, 34, 46, -25, index * 2 + 1, "Spin")
		end
	end,
	RainbowVoid08 = function(model)
		for side = -1, 1, 2 do
			for index = 1, 3 do
				local z = 5 - index * 90 + side * 15
				addGem(model, side * (FRONT + index * 4), 26 + index * 6, z, 24, index * 2 + side)
			end
			addRing(model, side * MIDDLE, 105, -150, 70, 4 + side)
			addRing(model, side * MIDDLE, 105, -150, 40, 1 + side)
		end
	end,
}

-- Le schegge della strada che si dissolve: lastre che si staccano, salgono e diventano bianche.
local function addShards(model, startIndex)
	for side = -1, 1, 2 do
		for index = 1, 22 do
			local distance = random(0, 1)
			local size = random(7, 17) * (1 - distance * 0.35)
			local shard = addPart(
				model,
				"Shard",
				Vector3.new(size, 1.4, size),
				CFrame.new(
					side * (WALK_START + 12 + distance * 110),
					random(0, 6) + distance * random(20, 95),
					-random(16, LENGTH - 16)
				) * rotate(random(-35, 35), random(0, 90), random(-35, 35)),
				if index % 3 == 0 then WHITE else getColor(RAINBOW, startIndex + index),
				index % 3 == 0
			)
			setMotion(shard, "Bob")
		end
		for index = 1, 3 do
			local height = random(240, 340)
			local column = addPole(
				model,
				"LightColumn",
				random(8, 18),
				height,
				CFrame.new(side * (MIDDLE + random(-35, 90)), height / 2 - 20, 40 - index * 92),
				getColor(PASTEL, startIndex + index * 2),
				true
			)
			column.Transparency = 0.45
		end
	end
end

-- Le statue che fanno la guardia all'ultimo tratto, una davanti all'altra.
local function addGuardians(model, z)
	for side = -1, 1, 2 do
		blocks.addVectorModel(
			model,
			"RainbowVoidGuardian",
			CFrame.new(side * 150, -6, z) * rotate(0, 180 - side * 28, 0)
		)
	end
end

for index = 9, 12 do
	MODULES[`RainbowVoid{if index < 10 then "0" else ""}{index}`] = function(model)
		addShards(model, index)
		local side = if index % 2 == 0 then 1 else -1
		addGem(model, side * 100, 62, -90, 26, index)
		addRing(model, -side * 260, 150, -190, 60, index)
		if index % 2 == 1 then
			addGuardians(model, -140)
		end
	end
end

-- Il monumento chiude la strada: attorno solo luce.
MODULES.RainbowVoid13 = function(model)
	addShards(model, 3)
	blocks.addVectorModel(model, "RainbowVoidMonument", CFrame.new(0, 0, -170) * rotate(0, 180, 0))
end

-- Gli oggetti di Vector da primo piano, a turno lungo il bordo strada.
local PROPS = { "Crystals", "Signal", "Flower", "Trophy", "Lantern", "Flags" }
local function addProps(model, startIndex)
	for side = -1, 1, 2 do
		for place = 1, 4 do
			local id = getColor(PROPS, startIndex + place * 2 + (if side > 0 then 1 else 0))
			blocks.addVectorModel(
				model,
				ZONE_ID .. id,
				CFrame.new(side * random(70, 78), 0, 20 - place * 72)
					* rotate(0, 180 - side * random(15, 50), 0),
				random(0.9, 1.35)
			)
		end
	end
end

-- Cristalli che escono da terra, inclinati a ventaglio.
local function addCrystalCluster(parent, x, y, z, height, index)
	for spike = -1, 1 do
		local length = height * (if spike == 0 then 1 else 0.62)
		local base = CFrame.new(x, y, z) * rotate(0, index * 37, spike * -24)
		local width = height * 0.2
		addPart(
			parent,
			"Crystal",
			Vector3.new(width, length, width),
			base * CFrame.new(0, length / 2, 0) * rotate(0, 45, 0),
			getColor(RAINBOW, index + spike),
			spike == 0
		)
	end
end

local function addCloud(parent, x, y, z, size, colorHex)
	for puff = -1, 1 do
		local scale = if puff == 0 then 1 else random(0.55, 0.75)
		addBlob(
			parent,
			"Cloud",
			Vector3.new(size * scale, size * 0.5 * scale, size * 0.7 * scale),
			CFrame.new(
				x + puff * size * 0.5,
				y - size * 0.06 * math.abs(puff),
				z + puff * size * 0.1
			),
			colorHex or WHITE
		)
	end
end

-- Pianeta con l'anello: l'anello è un disco più largo della sfera.
local function addPlanet(parent, x, y, z, size, index)
	local center = CFrame.new(x, y, z) * rotate(18, 0, (index % 2 * 2 - 1) * 22)
	addBlob(parent, "Planet", Vector3.new(size, size, size), center, getColor(RAINBOW, index))
	addPole(parent, "PlanetRing", size * 1.9, size * 0.03, center, getColor(PASTEL, index + 3))
	addPole(parent, "PlanetRing", size * 1.5, size * 0.05, center, getColor(RAINBOW, index + 2))
end

-- Lastre sospese a scala, come pezzi di strada perduti.
local function addSteps(parent, x, y, z, side, index)
	for step = 1, 5 do
		local slab = addPart(
			parent,
			"LostSlab",
			Vector3.new(15, 1.6, 10),
			CFrame.new(x + side * step * 11, y + step * 6, z - step * 9) * rotate(0, side * 20, 0),
			getColor(RAINBOW, index + step)
		)
		setMotion(slab, "Bob", step / 5)
	end
end

local function addLitTower(parent, x, z, height, index)
	local width = height * 0.2
	for floor = 1, 4 do
		local size = width * (1.25 - floor * 0.2)
		addPart(
			parent,
			"Tower",
			Vector3.new(size, height / 4, size),
			CFrame.new(x, (floor - 0.5) * height / 4, z) * rotate(0, floor * 22, 0),
			getColor(PASTEL, index + floor)
		)
		addPart(
			parent,
			"TowerLight",
			Vector3.new(size * 1.12, 2.4, size * 1.12),
			CFrame.new(x, floor * height / 4, z) * rotate(0, floor * 22, 0),
			getColor(RAINBOW, index + floor),
			true
		)
	end
end

local function getPartCount(model)
	local count = 0
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

-- Riempie gli spazi tra gli oggetti grandi fino a partLimit pezzi. Restano bassi: più alti nasconderebbero
-- lo sfondo lontano, che è ciò che fa sembrare enorme la zona.
local function addDetails(model, partLimit, startIndex, hasGround)
	local turn = startIndex
	while getPartCount(model) < partLimit do
		turn += 1
		local side = if turn % 2 == 0 then 1 else -1
		local z = -random(20, LENGTH - 20)
		local kind = turn % 7
		if kind == 0 then
			addCloud(model, side * random(150, 440), random(60, 240), z, random(26, 56))
		elseif kind == 1 then
			addSteps(
				model,
				side * random(112, 150),
				random(22, 90),
				math.max(z, 65 - LENGTH),
				side,
				turn
			)
		elseif kind == 2 and hasGround then
			addLitTower(model, side * random(150, 330), z, random(46, 84), turn)
		elseif kind == 3 and hasGround then
			addCrystalCluster(model, side * random(118, 170), -2, z, random(18, 36), turn)
		elseif kind == 4 then
			addPlanet(model, side * random(180, 440), random(90, 210), z, random(12, 28), turn)
		elseif kind == 5 and hasGround then
			addCrystalCluster(model, side * random(200, 440), -4, z, random(34, 64), turn)
		else
			addGem(model, side * random(118, 340), random(60, 190), z, random(8, 16), turn)
		end
	end
end

local names = {}
for name in MODULES do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	blocks.setSeed(4099 * index)
	local model = blocks.createModel(name, LENGTH)
	if index <= 8 then
		addKeys(model, index * 2)
		addSmallShapes(model, -1, index)
		addSmallShapes(model, 1, index + 3)
	end
	MODULES[name](model)
	if index <= 12 then
		addProps(model, index)
	end
	addDetails(
		model,
		if index <= 8 then 290 elseif index <= 12 then 220 else 150,
		index * 3,
		index <= 8
	)
	blocks.save(model, `{FOLDER}/ZoneModules/{name}.rbxm`)
end

-- Lo sfondo lontano: tratti lunghi 1500 studs, larghi 12000, su un mare di nuvole molto più in basso della
-- strada. Dal bordo della terra, a 500 studs, fino all'orizzonte.
local FAR_LENGTH, FAR_COUNT = 1500, 6
local SEA_Y = -90
local SEA_HEXES = { "#B9A8F2", "#AFB4F7", "#C4A6EE" }

local function addFarPeak(parent, x, z, height, index)
	local width = height * random(0.5, 0.7)
	for half = -1, 1, 2 do
		addPart(
			parent,
			"Peak",
			Vector3.new(width, height, width * 0.6),
			CFrame.new(x, SEA_Y + height / 2, z)
				* rotate(0, half * 90 + index * 9, 0)
				* CFrame.new(0, 0, -width * 0.3),
			getColor(PASTEL, if half > 0 then index else index + 1),
			false,
			"WedgePart"
		)
	end
	local glow = width * 0.16
	addPart(
		parent,
		"PeakGlow",
		Vector3.new(glow, glow, glow),
		CFrame.new(x, SEA_Y + height + glow * 1.3, z) * rotate(35.26, 0, 45),
		getColor(RAINBOW, index),
		true
	)
end

local function addFarIsland(parent, x, y, z, size, index)
	addPole(parent, "IsleTop", size, size * 0.12, CFrame.new(x, y, z), getColor(PASTEL, index + 3))
	addBlob(
		parent,
		"IsleRock",
		Vector3.new(size * 0.92, size * 0.9, size * 0.92),
		CFrame.new(x, y - size * 0.1, z),
		"#8F7BD6"
	)
	addCrystalCluster(parent, x, y, z, size * 0.7, index)
	addPart(
		parent,
		"IsleFall",
		Vector3.new(size * 0.14, size * 1.1, 4),
		CFrame.new(x, y - size * 0.55, z + size * 0.5),
		getColor(RAINBOW, index + 1),
		true
	).Transparency =
		0.3
end

local function buildFar(index)
	local name = `{ZONE_ID}Far0{index}`
	blocks.setSeed(7919 * index)
	local model = blocks.createModel(name, FAR_LENGTH)
	for column = -3, 2 do
		addPart(
			model,
			"Sea",
			Vector3.new(2000, 4, FAR_LENGTH),
			CFrame.new((column + 0.5) * 2000, SEA_Y - 2, -FAR_LENGTH / 2),
			getColor(SEA_HEXES, index)
		)
	end
	for side = -1, 1, 2 do
		local shift = index * 2 + (if side > 0 then 1 else 0)
		-- Il bordo della terra si perde tra le nuvole.
		for cloud = 1, 5 do
			local z = -(cloud - 0.5) * FAR_LENGTH / 5
			addCloud(model, side * random(720, 900), SEA_Y + 50, z, random(150, 240))
			addCloud(
				model,
				side * random(1300, 4200),
				SEA_Y + 30,
				z + random(-90, 90),
				random(300, 620),
				getColor(PASTEL, cloud + index)
			)
		end
		for isle = 1, 3 do
			addFarIsland(
				model,
				side * random(680, 1900),
				random(120, 760),
				-(isle - 0.3) * FAR_LENGTH / 3.4,
				random(110, 260),
				shift + isle * 2
			)
		end
		for peak = 1, 5 do
			local x = random(1700, 4800)
			-- Più lontano è, più è alto: dalla strada si vedono tutte le file.
			addFarPeak(
				model,
				side * x,
				-(peak - 0.5) * FAR_LENGTH / 5,
				math.min(420 + x * random(0.28, 0.46), 2000),
				shift + peak
			)
		end
		addPlanet(
			model,
			side * random(1800, 4400),
			random(1000, 1900),
			-random(200, 1300),
			random(260, 620),
			shift + 1
		)
	end
	local side = if index % 2 == 0 then 1 else -1
	addRainbowArch(model, side * random(1300, 1900), -400, random(520, 820), 0, SEA_Y, 10)
	blocks.addVectorModel(
		model,
		"RainbowVoidIsland",
		CFrame.new(-side * random(1000, 1450), random(160, 420), -900)
			* rotate(0, 180 + side * 24, 0),
		random(1.3, 2)
	)
	if index % 2 == 1 then
		blocks.addVectorModel(
			model,
			"RainbowVoidWhale",
			CFrame.new(side * 820, random(330, 430), -1150) * rotate(0, side * 62, 0),
			1.5
		)
	end
	blocks.save(model, `{FOLDER}/ZoneHorizons/{name}.rbxm`)
end
for index = 1, FAR_COUNT do
	buildFar(index)
end

-- Il traguardo: un arcobaleno che riempie l'orizzonte, una colonna di luce e, finché quello vero è troppo
-- lontano, una copia del monumento. Parte dove inizia l'ultimo modulo.
blocks.setSeed(1618)
local goal = blocks.createModel(`{ZONE_ID}Goal`, LENGTH)
addRainbowArch(goal, 0, -900, 1250, 0, SEA_Y, 20)
for ring, width in { 60, 150 } do
	local column =
		addPole(goal, "GoalLight", width, 2000, CFrame.new(0, 900, -700 - ring * 40), WHITE, true)
	column.Transparency = 0.35 + ring * 0.2
end
for side = -1, 1, 2 do
	for cloud = 1, 5 do
		addCloud(goal, side * cloud * 260, SEA_Y + 70, -820 + cloud * 30, 420 - cloud * 30)
	end
end
local goalCopy = roblox.Instance.new("Model")
goalCopy.Name = "GoalCopy"
goalCopy.Parent = goal
blocks.addVectorModel(goalCopy, "RainbowVoidMonument", CFrame.new(0, 0, -170) * rotate(0, 180, 0))
blocks.save(goal, `{FOLDER}/ZoneHorizons/{ZONE_ID}Goal.rbxm`)

-- L'attrazione: la balena celeste salta la strada da una pozza arcobaleno all'altra e si lascia dietro un
-- arcobaleno. Il movimento è Leap di AttractionMath: pozze, spruzzi e arco ne seguono posizioni e momenti.
blocks.setSeed(3141)
local attraction = blocks.createModel(ZONE_ID, LENGTH)
local POOL_X = 235
for side = -1, 1, 2 do
	for ring, hex in RAINBOW do
		addPole(
			attraction,
			"Pool",
			232 - ring * 22,
			1,
			CFrame.new(side * POOL_X, 1 + ring * 0.5, 0),
			hex,
			ring % 2 == 0
		)
	end
	for cloud = 1, 12 do
		local angle = cloud / 12 * math.pi * 2
		addBlob(
			attraction,
			"PoolCloud",
			Vector3.new(random(64, 86), random(26, 40), random(54, 72)),
			CFrame.new(side * POOL_X + math.cos(angle) * 122, 6, math.sin(angle) * 122),
			if cloud % 3 == 0 then getColor(PASTEL, cloud) else WHITE
		)
	end
	local splash = addPart(
		attraction,
		"Splash",
		Vector3.new(150, 1, 150),
		CFrame.new(side * POOL_X, 6, 0),
		WHITE
	)
	splash.Transparency = 1
	-- Esce a sinistra e si tuffa a destra: due spruzzi per pozza, muso e coda.
	for index, moment in if side < 0 then { 0.05, 0.28 } else { 0.68, 0.84 } do
		blocks.addBurst(splash, moment, {
			name = "Foam",
			count = 34,
			hexes = { WHITE, "#E8DCFF" },
			size = 50,
			speed = 190,
			lifetime = 1.7,
			texture = "smoke",
		})
		blocks.addBurst(splash, moment, {
			name = "Drops",
			count = if index == 1 then 60 else 36,
			hexes = RAINBOW,
			size = 22,
			speed = 340,
			lifetime = 2.1,
			texture = "sparkles",
		})
	end
end
local ARC_SEGMENTS, ARC_BAND = 12, 9
local function getArcPoint(side)
	return 330 * side, 175 - 450 * side * side
end
for segment = 1, ARC_SEGMENTS do
	-- Solo il tratto fuori dalle pozze.
	local from = -0.6 + (segment - 1) / ARC_SEGMENTS * 1.2
	local to = from + 1.2 / ARC_SEGMENTS
	local fromX, fromY = getArcPoint(from)
	local toX, toY = getArcPoint(to)
	local angle = math.atan2(toY - fromY, toX - fromX)
	local length = math.sqrt((toX - fromX) ^ 2 + (toY - fromY) ^ 2)
	local middle = CFrame.new((fromX + toX) / 2, (fromY + toY) / 2, 0) * CFrame.Angles(0, 0, angle)
	for band, hex in RAINBOW do
		local part = addPart(
			attraction,
			"Trail",
			Vector3.new(length + 4, ARC_BAND, 5),
			middle * CFrame.new(0, (4 - band) * ARC_BAND, 0),
			hex,
			true
		)
		part.Transparency = 0.25
		-- Compare dietro la coda.
		part:SetAttribute("ShowAt", math.min((from + 1) / 2 + 0.26, 0.95))
	end
end
local whale = blocks.addVectorModel(attraction, "RainbowVoidWhale", CFrame.new())
if whale then
	local mover = whale:FindFirstChild("SkyWhale")
	mover.Name = "Mover"
	-- Nello sfondo galleggia, qui salta.
	mover:SetAttribute("Motion", nil)
	mover:SetAttribute("MotionPhase", nil)
	mover.Parent = attraction
	-- Le gocce che perde mentre è sopra la strada.
	local belly = mover:FindFirstChild("Belly").CFrame.Position
	local spray = addPart(
		mover,
		"Spray",
		Vector3.new(130, 20, 300),
		CFrame.new(belly.X, belly.Y - 25, belly.Z),
		WHITE
	)
	spray.Transparency = 1
	for step = 0, 5 do
		blocks.addBurst(spray, 0.22 + step * 0.08, {
			name = "FallingDrops",
			count = 22,
			hexes = RAINBOW,
			size = 16,
			speed = 50,
			lifetime = 1.3,
			texture = "sparkles",
			falls = true,
		})
	end
	whale:Destroy()
end
blocks.save(attraction, `{FOLDER}/ZoneAttractions/{ZONE_ID}.rbxm`)

-- La zona intera, semplificata, per le viste dall'alto: strisce arcobaleno e archi enormi. Parte
-- dall'origine e si estende verso -Z come i moduli.
local ZONE_LENGTH = LENGTH * MODULE_COUNT
-- Un blocco di Roblox non supera i 2048 studs.
local STRIP_COUNT = 21
blocks.setSeed(2718)
local strip = blocks.createModel(ZONE_ID, ZONE_LENGTH)
for index = 1, STRIP_COUNT do
	local length = ZONE_LENGTH / STRIP_COUNT
	local z = -(index - 0.5) * length
	addPart(strip, "Ground", Vector3.new(1000, 1, length), CFrame.new(0, -1, z), "#F5F0FF")
	addPart(
		strip,
		"Road",
		Vector3.new(120, 1, length),
		CFrame.new(0, 0, z),
		getColor(RAINBOW, index),
		true
	)
	local side = if index % 2 == 0 then 1 else -1
	local height = random(300, 620)
	addPole(
		strip,
		"Column",
		150,
		height,
		CFrame.new(-side * 350, height / 2, z),
		getColor(PASTEL, index)
	)
	if index % 3 == 0 then
		addRainbowArch(strip, side * 330, z, 300, 0)
	end
end
blocks.addVectorModel(
	strip,
	"RainbowVoidMonument",
	CFrame.new(0, 0, 170 - ZONE_LENGTH) * rotate(0, 180, 0),
	2
)
blocks.save(strip, `{FOLDER}/MapLOD/{ZONE_ID}.rbxm`)
