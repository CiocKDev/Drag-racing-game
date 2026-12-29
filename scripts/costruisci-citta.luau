-- Costruisce con blocchi semplici i moduli della Città al Neon, sempre uguali a ogni lancio:
--   lune run scripts/costruisci-citta
-- Scrive src/ReplicatedStorage/Assets/ZoneModules/NeonCity<NN>.rbxm e la versione semplificata
-- Assets/MapLOD/NeonCity.rbxm. I modelli di Vector arrivano da prepara-zona. Misure: AGENTS.md.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local CFrame, Color3, Vector3 = roblox.CFrame, roblox.Color3, roblox.Vector3
local Enum, Instance = roblox.Enum, roblox.Instance

local FOLDER = "src/ReplicatedStorage/Assets/ZoneModules"
local LENGTH = 300
-- Distanze dal centro della strada: marciapiede, facciate in primo piano, palazzi medi e lontani.
local SIDEWALK_START, FRONT_START, MIDDLE_START, FAR_START = 41, 62, 150, 300

local PINK, CYAN, VIOLET, AMBER = "#FF3FA4", "#22E6FF", "#6A35FF", "#FFB23F"
local NEONS = { PINK, CYAN, VIOLET, AMBER }
local FRONT_COLORS = { "#4A3596", "#6B3AA8", "#235C94", "#8A3585", "#2E4BA0" }
local MIDDLE_COLORS = { "#2C2162", "#3A2873", "#1F356B" }
local FAR_COLORS = { "#1D1645", "#251B55" }
local DARK, METAL = "#1A1433", "#5A5290"
local FAN_COLORS = { PINK, CYAN, AMBER, "#5BE584", "#FFFFFF", "#FF6A3D" }
local SKIN_COLORS = { "#F2C29B", "#8D5A3B", "#D99A6C" }

-- Numeri casuali ripetibili: uno strumento diverso non deve cambiare la città.
local seed = 1
local function random(low, high)
	seed = (seed * 16807) % 2147483647
	return low + (high - low) * seed / 2147483647
end
local function pick(list)
	return list[math.floor(random(0, #list - 0.001)) + 1]
end

local function addPart(parent, name, size, cframe, colorHex, isNeon, className)
	local part = Instance.new(className or "Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = Color3.fromHex(colorHex)
	part.Material = if isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	-- Le ombre di centinaia di palazzi costano molto e di notte non si vedono.
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function setMotion(instance, motion, phase)
	instance:SetAttribute("Motion", motion)
	instance:SetAttribute("MotionPhase", phase or random(0, 1))
	return instance
end

-- Un gruppo che si muove tutto insieme attorno a pivot.
local function addMovingGroup(parent, name, motion, pivot, phase)
	local group = Instance.new("Model")
	group.Name = name
	group.Parent = parent
	local root = addPart(group, "Root", Vector3.new(0.2, 0.2, 0.2), pivot, DARK)
	root.Transparency = 1
	group.PrimaryPart = root
	return setMotion(group, motion, phase)
end

-- Insegna rivolta verso chi arriva: cornice luminosa e pannello scuro su cui il gioco scrive.
local function addSign(parent, textId, center, width, height, colorHex)
	local frame = addPart(
		parent,
		"SignFrame",
		Vector3.new(width + 2, height + 2, 1),
		CFrame.new(center - Vector3.new(0, 0, 0.6)),
		colorHex,
		true
	)
	local board =
		addPart(parent, "SignBoard", Vector3.new(width, height, 1), CFrame.new(center), DARK)
	board:SetAttribute("SignText", textId)
	return frame
end

-- Finestre a strisce sulle due facce che si vedono correndo: verso la strada e verso chi arriva.
local function addWindows(parent, frame, side, width, height, depth, rowCount)
	local colorHex = pick({ AMBER, AMBER, CYAN, PINK, VIOLET })
	for row = 1, rowCount do
		local y = height * (row - 0.35) / rowCount
		local share = random(0.45, 0.8)
		local shift = random(-0.08, 0.08)
		addPart(
			parent,
			"Window",
			Vector3.new(0.6, 3.6, width * share),
			frame * CFrame.new(-side * depth / 2, y, width * shift),
			if random(0, 1) < 0.2 then pick(NEONS) else colorHex,
			true
		)
		addPart(
			parent,
			"Window",
			Vector3.new(depth * random(0.4, 0.75), 3.6, 0.6),
			frame * CFrame.new(depth * shift, y, width / 2),
			if random(0, 1) < 0.2 then pick(NEONS) else colorHex,
			true
		)
	end
end

local function addRoof(parent, frame, side, width, depth)
	local kind = pick({ "Tank", "Antenna", "Ring", "Wedge" })
	if kind == "Tank" then
		local size = math.min(width, depth) * 0.42
		local tank = addPart(
			parent,
			"RoofTank",
			Vector3.new(size, size, size),
			frame * CFrame.new(0, size * 0.75, 0) * CFrame.Angles(0, 0, math.pi / 2),
			pick(FRONT_COLORS)
		)
		tank.Shape = Enum.PartType.Cylinder
		addPart(
			parent,
			"RoofTankLegs",
			Vector3.new(size * 0.7, size * 0.4, size * 0.7),
			frame * CFrame.new(0, size * 0.15, 0),
			DARK
		)
	elseif kind == "Antenna" then
		addPart(parent, "Antenna", Vector3.new(1.2, 22, 1.2), frame * CFrame.new(0, 11, 0), METAL)
		local beacon = addPart(
			parent,
			"Beacon",
			Vector3.new(3.5, 3.5, 3.5),
			frame * CFrame.new(0, 22, 0),
			PINK,
			true
		)
		beacon.Shape = Enum.PartType.Ball
		setMotion(beacon, "Blink")
	elseif kind == "Ring" then
		-- Un ologramma che gira sul tetto.
		local pivot = frame * CFrame.new(0, 13, 0)
		local group = addMovingGroup(parent, "Hologram", "Spin", pivot)
		local colorHex = pick(NEONS)
		for corner = 0, 3 do
			addPart(
				group,
				"HologramBar",
				Vector3.new(15, 1.6, 1.6),
				pivot
					* CFrame.Angles(0, 0, corner * math.pi / 2 + math.pi / 4)
					* CFrame.new(0, 7.5, 0),
				colorHex,
				true
			)
		end
	else
		addPart(
			parent,
			"RoofWedge",
			Vector3.new(width, 12, depth),
			frame * CFrame.new(0, 6, 0) * CFrame.Angles(0, -side * math.pi / 2, 0),
			pick(FRONT_COLORS),
			false,
			"WedgePart"
		)
	end
end

-- Palazzo storto: blocchi impilati, ognuno un po' girato e più largo o più stretto di quello sotto.
-- x è la distanza della facciata dal centro della strada, z il centro del palazzo.
local function addFrontBuilding(parent, side, z, width, depth, height, x)
	local frontX = x or FRONT_START
	local frame = CFrame.new(side * (frontX + depth / 2 + 3), 0, z)
	local colorHex = pick(FRONT_COLORS)
	local blockCount = if height > 50 then 3 else 2
	local lean = random(1.5, 3.5) * (if random(0, 1) < 0.5 then -1 else 1)
	for block = 1, blockCount do
		local blockHeight = height / blockCount * random(0.88, 1.1)
		local scale = if block == 1 then 1 else random(0.82, 1.08)
		frame *= CFrame.Angles(
			math.rad(random(-1.5, 1.5)),
			math.rad(random(-4, 4)),
			math.rad(if block % 2 == 1 then lean else -lean * 1.3)
		)
		local blockWidth, blockDepth = width * scale, depth * scale
		addPart(
			parent,
			"Building",
			Vector3.new(blockDepth, blockHeight + 3, blockWidth),
			frame * CFrame.new(0, blockHeight / 2 - 1.5, 0),
			colorHex
		)
		addWindows(
			parent,
			frame,
			side,
			blockWidth,
			blockHeight,
			blockDepth,
			math.max(1, math.floor(blockHeight / 15))
		)
		frame *= CFrame.new(0, blockHeight, 0)
		addPart(
			parent,
			"Trim",
			Vector3.new(blockDepth + 2, 1.4, blockWidth + 2),
			frame,
			pick(NEONS),
			true
		)
	end
	addRoof(parent, frame, side, width * 0.8, depth * 0.8)
end

local function addMiddleBuilding(parent, side, z, width, depth, height)
	local frame = CFrame.new(side * (MIDDLE_START + random(0, 35) + depth / 2), 0, z)
		* CFrame.Angles(math.rad(random(-2, 2)), math.rad(random(-8, 8)), math.rad(random(-4, 4)))
	addPart(
		parent,
		"MiddleBuilding",
		Vector3.new(depth, height, width),
		frame * CFrame.new(0, height / 2 - 4, 0),
		pick(MIDDLE_COLORS)
	)
	local colorHex = pick({ AMBER, CYAN, PINK })
	for row = 1, 4 do
		addPart(
			parent,
			"Window",
			Vector3.new(depth * random(0.35, 0.8), 3, 0.8),
			frame * CFrame.new(0, height * (0.35 + row * 0.14), width / 2),
			colorHex,
			true
		)
	end
	addPart(
		parent,
		"Trim",
		Vector3.new(depth + 2, 2, width + 2),
		frame * CFrame.new(0, height - 4, 0),
		pick(NEONS),
		true
	)
end

local function addFarBuilding(parent, side, z, width, height)
	local frame = CFrame.new(side * (FAR_START + random(0, 110) + 40), 0, z)
		* CFrame.Angles(0, 0, math.rad(random(-3, 3)))
	addPart(
		parent,
		"FarBuilding",
		Vector3.new(80, height, width),
		frame * CFrame.new(0, height / 2 - 5, 0),
		pick(FAR_COLORS)
	)
	for column = -1, 1, 2 do
		addPart(
			parent,
			"Window",
			Vector3.new(4, height * random(0.25, 0.5), 1),
			frame * CFrame.new(column * 20, height * 0.65, width / 2),
			pick({ VIOLET, CYAN, PINK }),
			true
		)
	end
	local beacon = addPart(
		parent,
		"Beacon",
		Vector3.new(7, 7, 7),
		frame * CFrame.new(0, height, 0),
		PINK,
		true
	)
	setMotion(beacon, "Blink")
end

-- Gru normale, di sfondo: il braccio gira piano. Quella gigante sopra la strada è un modello a parte.
local function addCrane(parent, side, z)
	local x, height = side * (MIDDLE_START - 14), 175
	addPart(parent, "CraneMast", Vector3.new(6, height, 6), CFrame.new(x, height / 2, z), AMBER)
	local pivot = CFrame.new(x, height, z)
	local arm = addMovingGroup(parent, "CraneArm", "Turn", pivot)
	addPart(arm, "Jib", Vector3.new(96, 4, 4), pivot * CFrame.new(-side * 26, 4, 0), AMBER)
	addPart(arm, "Counterweight", Vector3.new(14, 11, 9), pivot * CFrame.new(side * 20, 1, 0), DARK)
	addPart(arm, "Cabin", Vector3.new(9, 9, 9), pivot * CFrame.new(0, -1, 5), CYAN, true)
	addPart(
		arm,
		"JibLight",
		Vector3.new(96, 0.8, 0.8),
		pivot * CFrame.new(-side * 26, 1.6, 2),
		PINK,
		true
	)
	addPart(arm, "Cable", Vector3.new(0.8, 46, 0.8), pivot * CFrame.new(-side * 60, -20, 0), METAL)
	addPart(arm, "Load", Vector3.new(14, 10, 14), pivot * CFrame.new(-side * 60, -46, 0), VIOLET)
end

local function addStreet(parent, side)
	local width = FRONT_START + 3 - SIDEWALK_START
	addPart(
		parent,
		"Sidewalk",
		Vector3.new(width, 1.2, LENGTH),
		CFrame.new(side * (SIDEWALK_START + width / 2), 0.1, -LENGTH / 2),
		"#332A66"
	)
	addPart(
		parent,
		"Curb",
		Vector3.new(0.8, 1.6, LENGTH),
		CFrame.new(side * SIDEWALK_START, 0.4, -LENGTH / 2),
		if side < 0 then PINK else CYAN,
		true
	)
	-- Riflessi delle insegne sul marciapiede bagnato.
	for index = 1, 3 do
		local reflection = addPart(
			parent,
			"Reflection",
			Vector3.new(random(9, 16), 0.1, random(14, 34)),
			CFrame.new(
				side * (SIDEWALK_START + width / 2),
				0.76,
				-LENGTH * (index - random(0.3, 0.7)) / 3
			),
			pick(NEONS),
			true
		)
		reflection.Transparency = 0.75
	end
	for index = 1, 2 do
		local x, z = side * (SIDEWALK_START + 8), -LENGTH * (index - 0.62) / 2
		addPart(parent, "LampPole", Vector3.new(1.2, 26, 1.2), CFrame.new(x, 13, z), METAL)
		addPart(parent, "LampArm", Vector3.new(9, 1.2, 1.2), CFrame.new(x - side * 3, 26, z), METAL)
		local bulb = addPart(
			parent,
			"LampBulb",
			Vector3.new(4, 4, 4),
			CFrame.new(x - side * 6, 25, z),
			if index == 1 then CYAN else PINK,
			true
		)
		bulb.Shape = Enum.PartType.Ball
	end
end

-- Tifosi che saltano insieme, rivolti verso la strada. center è a terra, al centro del gruppo.
local function addFans(parent, center, count, spacing)
	local pivot = CFrame.new(center)
	local group = addMovingGroup(parent, "Fans", "Hop", pivot)
	for index = 1, count do
		local z = (index - (count + 1) / 2) * spacing
		local x, height = random(-0.8, 0.8), random(4, 5)
		addPart(
			group,
			"FanBody",
			Vector3.new(2.4, height, 2.8),
			pivot * CFrame.new(x, height / 2, z),
			pick(FAN_COLORS)
		)
		local head = addPart(
			group,
			"FanHead",
			Vector3.new(2.8, 2.8, 2.8),
			pivot * CFrame.new(x, height + 1.2, z),
			pick(SKIN_COLORS)
		)
		head.Shape = Enum.PartType.Ball
		if index % 3 == 2 then
			addPart(
				group,
				"FanLight",
				Vector3.new(0.7, 4.5, 0.7),
				pivot
					* CFrame.new(x, height + 4, z + 1.6)
					* CFrame.Angles(math.rad(random(-25, 25)), 0, 0),
				pick(NEONS),
				true
			)
		end
	end
end

local function addBarrier(parent, side, z, length)
	local x = side * (SIDEWALK_START + 7)
	addPart(parent, "Barrier", Vector3.new(1, 3.4, length), CFrame.new(x, 2.2, z), DARK)
	addPart(
		parent,
		"BarrierLight",
		Vector3.new(1.3, 0.7, length),
		CFrame.new(x, 4.1, z),
		AMBER,
		true
	)
end

local function addSidewalkFans(parent, side, z)
	addBarrier(parent, side, z, 46)
	addFans(parent, Vector3.new(side * (SIDEWALK_START + 11), 0.7, z - 11), 5, 4.2)
	addFans(parent, Vector3.new(side * (SIDEWALK_START + 11), 0.7, z + 11), 5, 4.2)
	addFans(parent, Vector3.new(side * (SIDEWALK_START + 15.5), 0.7, z), 6, 5)
end

-- Tribuna a gradoni con tre file di tifosi e un tetto luminoso.
local function addStand(parent, side, z, length)
	addBarrier(parent, side, z, length)
	for row = 1, 3 do
		local x, height = side * (SIDEWALK_START + 6 + row * 9), row * 6
		addPart(
			parent,
			"StandStep",
			Vector3.new(9, height, length),
			CFrame.new(x, height / 2, z),
			pick(FRONT_COLORS)
		)
		for half = -1, 1, 2 do
			addFans(parent, Vector3.new(x, height, z + half * length / 4), 4, length / 9)
		end
	end
	local roofX = side * (SIDEWALK_START + 27)
	addPart(
		parent,
		"StandRoof",
		Vector3.new(38, 2, length + 6),
		CFrame.new(roofX, 40, z) * CFrame.Angles(0, 0, side * math.rad(9)),
		"#4A3596"
	)
	addPart(
		parent,
		"StandRoofLight",
		Vector3.new(1.5, 1.5, length + 6),
		CFrame.new(side * (SIDEWALK_START + 8), 36.5, z),
		CYAN,
		true
	)
	addPart(
		parent,
		"StandBack",
		Vector3.new(3, 44, length + 6),
		CFrame.new(side * (SIDEWALK_START + 45), 21, z),
		"#2E1F5E"
	)
end

-- Monorotaia sopra la strada, con il treno che passa.
local function addMonorail(parent, z)
	local railY = 62
	addPart(parent, "Rail", Vector3.new(900, 4, 7), CFrame.new(0, railY, z), METAL)
	addPart(
		parent,
		"RailLight",
		Vector3.new(900, 1, 0.8),
		CFrame.new(0, railY - 1, z + 3.8),
		CYAN,
		true
	)
	for _, x in { -230, -72, 72, 230 } do
		addPart(
			parent,
			"RailPillar",
			Vector3.new(7, railY, 7),
			CFrame.new(x, railY / 2, z),
			"#332A66"
		)
	end
	local pivot = CFrame.new(0, railY + 9, z)
	local train = addMovingGroup(parent, "Train", "Glide", pivot)
	for wagon = -1, 1 do
		local center = pivot * CFrame.new(wagon * 45, 0, 0)
		addPart(train, "Wagon", Vector3.new(42, 13, 12), center, "#E9E4FF")
		addPart(
			train,
			"WagonWindow",
			Vector3.new(36, 5, 12.6),
			center * CFrame.new(0, 1.5, 0),
			AMBER,
			true
		)
		addPart(
			train,
			"WagonStripe",
			Vector3.new(42.4, 1.6, 12.6),
			center * CFrame.new(0, -4, 0),
			PINK,
			true
		)
	end
end

-- Riempie un lato di palazzi in primo piano tra due z, con una fessura tra l'uno e l'altro.
local function fillFront(parent, side, fromZ, toZ)
	local length = fromZ - toZ
	local count = math.max(1, math.floor(length / 58 + 0.5))
	local slot = length / count
	for index = 1, count do
		local z = fromZ - (index - 0.5) * slot
		addFrontBuilding(parent, side, z, slot - random(9, 18), random(38, 56), random(28, 68))
	end
end

local function fillBackground(parent, side, gapZ)
	for index = 1, 3 do
		local z = -LENGTH * (index - 0.5) / 3 + random(-8, 8)
		if not gapZ or math.abs(z - gapZ) > 50 then
			addMiddleBuilding(parent, side, z, random(62, 78), random(55, 80), random(120, 200))
		end
	end
	for index = 1, 2 do
		local z = -LENGTH * (index - 0.5) / 2 + random(-15, 15)
		if not gapZ or math.abs(z - gapZ) > 62 then
			addFarBuilding(parent, side, z, random(85, 115), random(210, 340))
		end
	end
end

-- Insegna sospesa sul marciapiede, a bandiera: sporge dalla facciata verso la strada.
local function addHangingSign(parent, side, z, y, textId, colorHex)
	addSign(parent, textId, Vector3.new(side * 55, y, z), 24, 9, colorHex)
	addPart(parent, "SignArm", Vector3.new(12, 1, 1), CFrame.new(side * 66, y + 3, z - 1.5), METAL)
end

-- Un modello fatto con Vector, preparato da prepara-zona.luau. placement è il suo posto nel modulo.
local function addVectorModel(parent, modelId, placement)
	local model = roblox.deserializeModel(fs.readFile(`blender/{modelId}.rbxm`))[1]
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			instance.CFrame = placement * instance.CFrame
		end
	end
	model.Parent = parent
	return model
end

-- Un edificio di Vector in primo piano, girato verso la strada. halfDepth è metà della sua profondità;
-- slotLength lo spazio che gli resta libero tra i palazzi del suo lato.
local function addStreetFront(parent, modelId, side, z, halfDepth, slotLength)
	addVectorModel(
		parent,
		modelId,
		CFrame.new(side * (FRONT_START + halfDepth), 0, z) * CFrame.Angles(0, side * math.pi / 2, 0)
	)
	fillFront(parent, side, 0, z + slotLength / 2)
	fillFront(parent, side, z - slotLength / 2, -LENGTH)
end

-- Per ogni modulo: ciò che ha di diverso dagli altri.
local MODULES = {
	NeonCity01 = function(model)
		addStand(model, -1, -80, 110)
		addStand(model, 1, -80, 110)
		fillFront(model, -1, -175, -LENGTH)
		fillFront(model, 1, -175, -LENGTH)
		addVectorModel(model, "NeonCityGate", CFrame.new(0, 0, -155))
		addHangingSign(model, -1, -200, 34, "Go", AMBER)
		addHangingSign(model, 1, -245, 30, "Drift", PINK)
		fillBackground(model, -1)
		fillBackground(model, 1)
	end,
	NeonCity02 = function(model)
		local crossZ = -150
		for _, side in { -1, 1 } do
			fillFront(model, side, 0, crossZ + 24)
			fillFront(model, side, crossZ - 24, -LENGTH)
			fillBackground(model, side, crossZ)
		end
		addMonorail(model, crossZ)
		addHangingSign(model, -1, -70, 32, "Hotel", CYAN)
		addHangingSign(model, 1, -235, 28, "Arcade", VIOLET)
	end,
	NeonCity03 = function(model)
		addStreetFront(model, "NeonCityGarage", -1, -150, 28, 92)
		fillFront(model, 1, 0, -LENGTH)
		addSidewalkFans(model, 1, -170)
		addHangingSign(model, 1, -60, 30, "Radio", AMBER)
		addHangingSign(model, -1, -235, 38, "Tires", CYAN)
		fillBackground(model, -1)
		fillBackground(model, 1)
	end,
	NeonCity04 = function(model)
		local craneZ = -150
		addVectorModel(model, "NeonCityCrane", CFrame.new(0, 0, craneZ))
		for _, side in { -1, 1 } do
			fillFront(model, side, 0, craneZ + 45)
			fillFront(model, side, craneZ - 45, -LENGTH)
			fillBackground(model, side)
		end
		addHangingSign(model, 1, -60, 32, "Turbo", PINK)
	end,
	NeonCity05 = function(model)
		addStreetFront(model, "NeonCityTower", -1, -90, 31, 66)
		fillFront(model, 1, 0, -LENGTH)
		addCrane(model, 1, -120)
		addHangingSign(model, 1, -90, 34, "Karaoke", PINK)
		addHangingSign(model, -1, -190, 30, "Drift", VIOLET)
		fillBackground(model, -1)
		fillBackground(model, 1)
	end,
	NeonCity06 = function(model)
		fillFront(model, -1, 0, -LENGTH)
		addStreetFront(model, "NeonCityNoodles", 1, -190, 26, 62)
		addSidewalkFans(model, -1, -110)
		addHangingSign(model, 1, -90, 30, "Arcade", AMBER)
		addHangingSign(model, -1, -250, 36, "Night", CYAN)
		fillBackground(model, -1)
		fillBackground(model, 1)
	end,
	NeonCity07 = function(model)
		fillFront(model, -1, 0, -LENGTH)
		fillFront(model, 1, 0, -LENGTH)
		addCrane(model, -1, -200)
		addHangingSign(model, -1, -80, 30, "Turbo", CYAN)
		addHangingSign(model, 1, -200, 36, "Night", PINK)
		fillBackground(model, -1)
		fillBackground(model, 1)
	end,
}

local names = {}
for name in MODULES do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	seed = 7919 * index
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("LengthStuds", LENGTH)
	-- Invisibile, all'inizio del modulo: porta il pivot.
	local root = addPart(model, "Root", Vector3.new(1, 1, 1), CFrame.new(), DARK)
	root.Transparency = 1
	model.PrimaryPart = root
	addStreet(model, -1)
	addStreet(model, 1)
	MODULES[name](model)
	fs.writeFile(`{FOLDER}/{name}.rbxm`, roblox.serializeModel({ model }))
	local partCount = 0
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			partCount += 1
		end
	end
	print(`{name}: {partCount} pezzi`)
end

-- La zona intera, semplificata, per le viste dall'alto: una striscia colorata, pochi palazzi enormi e la
-- gru ingrandita. Parte dall'origine e si estende verso -Z come i moduli.
local ZONE_LENGTH = LENGTH * 15
local STRIP_COUNT = 3
seed = 4242
local strip = Instance.new("Model")
strip.Name = "NeonCity"
strip:SetAttribute("LengthStuds", ZONE_LENGTH)
local stripRoot = addPart(strip, "Root", Vector3.new(1, 1, 1), CFrame.new(), DARK)
stripRoot.Transparency = 1
strip.PrimaryPart = stripRoot
for index = 1, STRIP_COUNT do
	-- Un blocco solo sarebbe più lungo di quanto permette Roblox (2048 studs).
	local length = ZONE_LENGTH / STRIP_COUNT
	local z = -(index - 0.5) * length
	addPart(strip, "Ground", Vector3.new(1000, 1, length), CFrame.new(0, -1, z), "#2C1A66")
	addPart(strip, "Road", Vector3.new(120, 1, length), CFrame.new(0, 0, z), VIOLET, true)
end
for _, side in { -1, 1 } do
	for index = 1, 10 do
		local z = -(index - 0.5) * ZONE_LENGTH / 10
		local height = random(160, 420)
		local frame = CFrame.new(side * random(220, 380), 0, z)
			* CFrame.Angles(0, 0, math.rad(random(-5, 5)))
		addPart(
			strip,
			"Building",
			Vector3.new(170, height, 230),
			frame * CFrame.new(0, height / 2, 0),
			pick(FRONT_COLORS)
		)
		addPart(
			strip,
			"Trim",
			Vector3.new(180, 14, 240),
			frame * CFrame.new(0, height, 0),
			pick(NEONS),
			true
		)
	end
end
local LANDMARK_SCALE = 3
local landmark = addVectorModel(strip, "NeonCityCrane", CFrame.new())
for _, instance in landmark:GetDescendants() do
	if instance:IsA("BasePart") then
		local rotation = instance.CFrame - instance.CFrame.Position
		instance.Size *= LANDMARK_SCALE
		instance.CFrame = CFrame.new(
			instance.CFrame.Position * LANDMARK_SCALE - Vector3.new(0, 0, 5.5 * LENGTH)
		) * rotation
	end
end
fs.writeFile("src/ReplicatedStorage/Assets/MapLOD/NeonCity.rbxm", roblox.serializeModel({ strip }))
