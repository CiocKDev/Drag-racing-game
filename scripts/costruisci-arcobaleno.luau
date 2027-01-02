-- Costruisce con blocchi semplici i moduli del Vuoto Arcobaleno, sempre uguali a ogni lancio:
--   lune run scripts/costruisci-arcobaleno
-- Scrive src/ReplicatedStorage/Assets/ZoneModules/RainbowVoid<NN>.rbxm e la versione semplificata
-- Assets/MapLOD/RainbowVoid.rbxm. Solo forme geometriche sospese nel bianco: da 01 a 08 si ripetono, da 09
-- a 12 tutto si scompone mentre la strada si dissolve, 13 è il monumento. In Assets/ZoneHorizons vanno lo
-- sfondo lontano, RainbowVoidFar<NN>, e il traguardo che si vede da tutta la zona, RainbowVoidGoal; in
-- Assets/ZoneAttractions/RainbowVoid la balena che salta la strada. I
-- modelli di Vector arrivano da prepara-zona: finché mancano il loro posto resta vuoto. Misure: AGENTS.md.

local roblox = require("@lune/roblox")

local AttractionMath = require("../src/ReplicatedStorage/Shared/AttractionMath")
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
local MIDDLE = 205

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
	local count = 6
	local length = LENGTH / count
	for side = -1, 1, 2 do
		for key = 1, count do
			addPart(
				parent,
				"Key",
				Vector3.new(WALK_WIDTH, 1.2, length - 5),
				CFrame.new(side * (WALK_START + WALK_WIDTH / 2), 0.3, -(key - 0.5) * length),
				getColor(RAINBOW, key + shift)
			)
		end
	end
end

-- Gli oggetti di Vector da primo piano.
local PROPS = { "Crystals", "Signal", "Flower", "Trophy", "Lantern", "Flags" }
local MODULES = {}

-- Un oggetto a lato della strada, girato verso chi arriva.
local function addProp(parent, id, side, x, z, scale)
	blocks.addVectorModel(
		parent,
		ZONE_ID .. id,
		CFrame.new(side * x, 0, z) * rotate(0, 180 - side * random(15, 35), 0),
		scale
	)
end

-- I moduli che si ripetono: pochi oggetti grandi e ben staccati, tre per lato. I giganti stanno nello sfondo
-- lontano, che scorre più piano: qui, a tutta velocità, non si farebbe in tempo a vederli.
local function addRoadside(model, index)
	for side = -1, 1, 2 do
		for place = 1, 3 do
			local z = 50 - place * 100
			local turn = index * 2 + place + (if side > 0 then 1 else 0)
			if (place + index) % 3 ~= 0 then
				addProp(model, getColor(PROPS, turn), side, 92, z, random(1.9, 2.3))
			elseif index % 3 == 0 then
				addTotem(model, side * 92, z, 1.15, turn)
			elseif index % 3 == 1 then
				addGem(model, side * 94, 40, z, 34, turn)
			else
				addPrism(model, side * 94, 4, z, 42, 60, side * 20, turn)
			end
		end
	end
end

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

-- Nell'ultimo tratto ci si va piano: uno davanti all'altro, a turno.
local function addProps(model, startIndex)
	for side = -1, 1, 2 do
		for place = 1, 2 do
			local id = getColor(PROPS, startIndex + place * 2 + (if side > 0 then 1 else 0))
			addProp(model, id, side, random(84, 92), 75 - place * 150, random(1.7, 2.2))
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

local function getPartCount(model)
	local count = 0
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

-- Nell'ultimo tratto riempie gli spazi tra gli oggetti grandi fino a partLimit pezzi. Restano bassi: più
-- alti nasconderebbero lo sfondo lontano, che è ciò che fa sembrare enorme la zona.
local function addDetails(model, partLimit, startIndex)
	local turn = startIndex
	while getPartCount(model) < partLimit do
		turn += 1
		local side = if turn % 2 == 0 then 1 else -1
		local z = -random(20, LENGTH - 20)
		local kind = turn % 4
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
		elseif kind == 2 then
			addPlanet(model, side * random(180, 440), random(90, 210), z, random(12, 28), turn)
		else
			addGem(model, side * random(118, 340), random(60, 190), z, random(8, 16), turn)
		end
	end
end

for index = 1, 8 do
	MODULES[`RainbowVoid0{index}`] = function(model)
		addKeys(model, index * 2)
		addRoadside(model, index)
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
	MODULES[name](model)
	if index > 8 then
		if index <= 12 then
			addProps(model, index)
		end
		addDetails(model, if index <= 12 then 220 else 150, index * 3)
	end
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

-- I laghi di nuvole da cui salta la balena, fuori dalla terra: uno per lato, a metà dei tratti dispari.
local LAKE_X, LAKE_Y, LAKE_Z, LAKE_RADIUS = 889, 10, 232, 300
local WHALE_SCALE = 2.2

-- Dove passa la balena nel tratto: punti lungo il suo corpo, in volo in tutti e due i versi.
local flightPoints = {}
for step = 0, 50 do
	local pose = AttractionMath.getPose("Leap", step / 50)
	for turn = 0, 180, 180 do
		for body = -2, 2 do
			local place = CFrame.new(0, 0, -FAR_LENGTH / 2)
				* rotate(0, turn, 0)
				* CFrame.new(pose.x, pose.y, pose.z)
				* rotate(0, pose.turnDegrees, 0)
				* rotate(pose.pitchDegrees, 0, 0)
				* CFrame.new(0, 0, body * 105 * WHALE_SCALE)
			table.insert(flightPoints, place.Position)
		end
	end
end
for side = -1, 1, 2 do
	table.insert(flightPoints, Vector3.new(side * LAKE_X, 60, side * LAKE_Z - FAR_LENGTH / 2))
end

local function isInFlight(group)
	for _, part in group:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			for index, point in flightPoints do
				-- Gli ultimi due sono i laghi, con il loro bordo di nuvole.
				local clear = if index > #flightPoints - 2 then LAKE_RADIUS + 130 else 300
				local near = part.CFrame:Inverse() * point
				local offset = Vector3.new(
					math.max(math.abs(near.X) - half.X, 0),
					math.max(math.abs(near.Y) - half.Y, 0),
					math.max(math.abs(near.Z) - half.Z, 0)
				)
				if offset.Magnitude < clear then
					return true
				end
			end
		end
	end
	return false
end

-- Aggiunge a un tratto ciò che costruisce build. Dove passa la balena cerca un altro posto, e se non lo
-- trova lascia libero.
local function addClear(model, hasLake, build)
	for _ = 1, 8 do
		local group = roblox.Instance.new("Model")
		group.Name = "Place"
		build(group)
		if not hasLake or not isInFlight(group) then
			group.Parent = model
			return
		end
		group:Destroy()
	end
end

local function addLake(model, side)
	local x, z = side * LAKE_X, side * LAKE_Z - FAR_LENGTH / 2
	addBlob(
		model,
		"LakeCloud",
		Vector3.new(LAKE_RADIUS * 2.5, 190, LAKE_RADIUS * 2.5),
		CFrame.new(x, LAKE_Y - 85, z),
		WHITE
	)
	for ring, hex in RAINBOW do
		addPole(
			model,
			"Lake",
			LAKE_RADIUS * 2 * (1 - ring * 0.1),
			4,
			CFrame.new(x, LAKE_Y + ring * 2, z),
			hex,
			ring % 2 == 0
		)
	end
	for cloud = 1, 10 do
		local angle = cloud / 10 * math.pi * 2
		addBlob(
			model,
			"LakeCloud",
			Vector3.new(random(200, 240), random(90, 130), random(200, 240)),
			CFrame.new(
				x + math.cos(angle) * LAKE_RADIUS * 1.05,
				LAKE_Y + 10,
				z + math.sin(angle) * LAKE_RADIUS * 1.05
			),
			if cloud % 2 == 0 then getColor(PASTEL, cloud) else WHITE
		)
	end
end

-- I giganti: le stesse cose del bordo strada, alte come palazzi. Stanno sulla terra, oltre i moduli, e
-- scorrono con il paesaggio: sono loro che si guardano passando.
local function addGiantProp(id, scale)
	return function(group, side, x, z)
		addProp(group, id, side, x, z, scale)
	end
end
local GIANTS = {
	addGiantProp("Trophy", 10),
	function(group, side, x, z)
		addRainbowArch(group, side * (x + 20), z, 135, side * -18, 0, 7)
	end,
	addGiantProp("Flower", 9),
	function(group, side, x, z)
		addSpiral(group, side * x, z, 75, 340, 14)
	end,
	addGiantProp("Crystals", 9),
	function(group, side, x, z)
		addRing(group, side * x, 175, z, 110, 2)
		addGem(group, side * x, 175, z, 62, 5)
	end,
	addGiantProp("Prism", 1.7),
	addGiantProp("Lantern", 9),
	function(group, side, x, z)
		addTotem(group, side * x, z, 5.5, 3)
	end,
	addGiantProp("Signal", 9),
	function(group, side, x, z)
		addFrames(group, side * x, 130, z + 40, 190, 7)
	end,
	addGiantProp("Flags", 9),
}

local function buildFar(index)
	local name = `{ZONE_ID}Far0{index}`
	blocks.setSeed(7919 * index)
	local model = blocks.createModel(name, FAR_LENGTH)
	local hasLake = index % 2 == 1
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
		if hasLake then
			addLake(model, side)
		end
		for place = 1, 3 do
			local build =
				getColor(GIANTS, (index - 1) * 6 + place * 2 + (if side > 0 then 1 else 0))
			addClear(model, hasLake, function(group)
				build(group, side, random(365, 400), -FAR_LENGTH * (place - random(0.35, 0.65)) / 3)
			end)
		end
		-- Il bordo della terra si perde tra le nuvole.
		for cloud = 1, 3 do
			local z = -(cloud - 0.5) * FAR_LENGTH / 3
			addClear(model, hasLake, function(group)
				addCloud(group, side * random(720, 900), SEA_Y + 50, z, random(220, 320))
			end)
			addClear(model, hasLake, function(group)
				addCloud(
					group,
					side * random(1300, 4200),
					SEA_Y + 30,
					z + random(-90, 90),
					random(450, 800),
					getColor(PASTEL, cloud + index)
				)
			end)
		end
		for isle = 1, 2 do
			addClear(model, hasLake, function(group)
				addFarIsland(
					group,
					side * random(900, 2600),
					random(160, 900),
					-(isle - 0.4) * FAR_LENGTH / 2.2,
					random(240, 440),
					shift + isle * 2
				)
			end)
		end
		for peak = 1, 4 do
			addClear(model, hasLake, function(group)
				local x = random(2100, 4800)
				-- Più lontano è, più è alto: dalla strada si vedono tutte le file.
				addFarPeak(
					group,
					side * x,
					-(peak - 0.5) * FAR_LENGTH / 4,
					math.min(420 + x * random(0.28, 0.46), 2000),
					shift + peak
				)
			end)
		end
		addPlanet(
			model,
			side * random(2200, 4400),
			random(1100, 1900),
			-random(200, 1300),
			random(380, 800),
			shift + 1
		)
	end
	if not hasLake then
		local side = if index % 4 < 2 then 1 else -1
		addRainbowArch(model, side * random(2100, 2500), -400, random(650, 900), 0, SEA_Y, 8)
		-- L'isola volante e la statua che la guarda, dove la balena non passa.
		blocks.addVectorModel(
			model,
			"RainbowVoidIsland",
			CFrame.new(-side * random(1250, 1500), random(160, 380), -800)
				* rotate(0, 180 + side * 24, 0),
			random(2, 2.5)
		)
		blocks.addVectorModel(
			model,
			"RainbowVoidGuardian",
			CFrame.new(side * 1050, SEA_Y, -750) * rotate(0, 180 - side * 35, 0),
			3.2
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

-- L'attrazione: la balena celeste salta la strada da un lago all'altro e si lascia dietro un arcobaleno. Il
-- movimento è Leap di AttractionMath: spruzzi, schizzi e arco ne seguono posizioni e momenti.
blocks.setSeed(3141)
local attraction = blocks.createModel(ZONE_ID, LENGTH)
for side = -1, 1, 2 do
	local center = CFrame.new(side * LAKE_X, LAKE_Y + 10, side * LAKE_Z)
	local splash = addPart(attraction, "Splash", Vector3.new(380, 1, 380), center, WHITE)
	splash.Transparency = 1
	-- Esce a sinistra e si tuffa a destra: due spruzzi per lago, muso e coda.
	local moments = if side < 0 then { 0.04, 0.14 } else { 0.79, 0.89 }
	for _, moment in moments do
		blocks.addBurst(splash, moment, {
			name = "Foam",
			count = 36,
			hexes = { WHITE, "#E8DCFF" },
			size = 90,
			speed = 420,
			lifetime = 1.8,
			texture = "smoke",
		})
	end
	-- Da lontano le particelle sono puntini: gli schizzi grandi sono pezzi veri, che saltano a raggiera.
	for drop = 1, 18 do
		local size = random(46, 92)
		local blob = addBlob(
			attraction,
			"Drop",
			Vector3.new(size, size * 1.25, size),
			center * rotate(0, drop * 20, 0) * CFrame.new(0, -60, -random(110, 190)),
			if drop % 3 == 0 then WHITE else getColor(RAINBOW, drop)
		)
		blob.Transparency = 1
		blob:SetAttribute("JumpAt", moments[drop % 2 + 1] - 0.02)
		blob:SetAttribute("JumpHeight", random(260, 560))
		blob:SetAttribute("JumpLength", random(60, 190))
	end
end

-- L'arco segue il centro della balena, solo tra un lago e l'altro, e compare dietro la coda.
local ARC_SEGMENTS, ARC_BAND = 11, 22
local ARC_FROM, ARC_TO = 0.115, 0.885
local function getArcPoint(segment)
	local progress = ARC_FROM + (ARC_TO - ARC_FROM) * segment / ARC_SEGMENTS
	local pose = AttractionMath.getPose("Leap", progress)
	return Vector3.new(pose.x, pose.y, pose.z), progress
end
for segment = 1, ARC_SEGMENTS do
	local from = getArcPoint(segment - 1)
	local to, progress = getArcPoint(segment)
	local middle = CFrame.lookAt((from + to) / 2, to)
	for band, hex in RAINBOW do
		local part = addPart(
			attraction,
			"Trail",
			Vector3.new(14, ARC_BAND, (to - from).Magnitude + 10),
			middle * CFrame.new(0, (4 - band) * ARC_BAND, 0),
			hex,
			true
		)
		part.Transparency = 0.25
		part:SetAttribute("ShowAt", math.min(progress + 0.15, 0.95))
	end
end
local whale = blocks.addVectorModel(attraction, "RainbowVoidWhale", CFrame.new(), WHALE_SCALE)
if whale then
	local mover = whale:FindFirstChild("SkyWhale")
	mover.Name = "Mover"
	mover:SetAttribute("Motion", nil)
	mover:SetAttribute("MotionPhase", nil)
	mover.Parent = attraction
	-- Le gocce che perde mentre è sopra la strada.
	local belly = mover:FindFirstChild("Belly").CFrame.Position
	local spray = addPart(
		mover,
		"Spray",
		Vector3.new(260, 20, 620),
		CFrame.new(belly.X, belly.Y - 50, belly.Z),
		WHITE
	)
	spray.Transparency = 1
	for step = 0, 5 do
		blocks.addBurst(spray, 0.24 + step * 0.08, {
			name = "FallingDrops",
			count = 22,
			hexes = RAINBOW,
			size = 34,
			speed = 110,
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
