-- Trasforma i modelli importati in Studio in pezzi pronti per una zona:
--   lune run scripts/prepara-zona TropicalBeach
-- Scrive blender/<Id>.rbxm, che costruisci-<zona>.luau mette nei moduli, e i souvenir in
-- src/ReplicatedStorage/Assets/Souvenirs. Poi va lanciato costruisci-<zona>.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local importedModel = require("./modello-importato")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Instance = roblox.Instance
local setUpPart, toVector = importedModel.setUpPart, importedModel.toVector

-- sign: il testo del pannello e se guarda chi arriva (il retro di Roblox) o la strada (il davanti).
-- groups: i pezzi che si muovono insieme attorno a un punto messo in Blender.
local MODELS = {
	NeonCityCrane = {
		groups = {
			HangingCar = {
				motion = "Swing",
				point = "HangPoint",
				parts = { "HangingBody", "HangingDark", "HangingNeon" },
			},
		},
	},
	NeonCityGate = {
		sign = { textId = "City", facesBack = true },
		groups = {
			LeftTurbine = { motion = "Roll", point = "TurbineLeftPivot", parts = { "TurbineLeft" } },
			RightTurbine = {
				motion = "Roll",
				point = "TurbineRightPivot",
				parts = { "TurbineRight" },
			},
		},
	},
	NeonCityGarage = { sign = { textId = "Garage" }, groups = {} },
	NeonCityTower = {
		sign = { textId = "Tower" },
		groups = {
			Speedometer = { motion = "Rev", point = "NeedlePivot", parts = { "Needle" } },
		},
	},
	NeonCityNoodles = {
		sign = { textId = "Noodles" },
		groups = {
			LiftedNoodles = {
				motion = "Bob",
				point = "NoodlesPivot",
				parts = { "Noodles", "Chopsticks" },
			},
		},
	},
	TropicalBeachWave = {
		groups = {
			SurfingCrab = {
				motion = "Swing",
				point = "CrabPoint",
				parts = { "CrabShell", "CrabEyes", "CrabBoard" },
			},
		},
	},
	TropicalBeachCoconutBar = {
		sign = { textId = "CoconutBar" },
		groups = {
			Umbrella = {
				motion = "Spin",
				point = "UmbrellaPoint",
				parts = { "UmbrellaMain", "UmbrellaStripes", "UmbrellaPole" },
			},
		},
	},
	TropicalBeachSurfShop = {
		sign = { textId = "SurfShop" },
		groups = {
			RoofBoard = {
				motion = "Turn",
				point = "RoofBoardPoint",
				parts = { "RoofBoardMain", "RoofBoardStripes" },
			},
		},
	},
	RainbowVoidMonument = {
		groups = {
			MonumentStar = {
				motion = "Spin",
				point = "StarPoint",
				parts = { "StarBody", "StarCoreNeon" },
			},
		},
	},
	RainbowVoidGuardian = { groups = {} },
	RainbowVoidIsland = { groups = {} },
	RainbowVoidWhale = {
		groups = {
			SkyWhale = {
				motion = "Drift",
				point = "WhalePoint",
				parts = {
					"Body",
					"Belly",
					"Fins",
					"Eyes",
					"StripesNeon",
					"StarsNeon",
					"Saddle",
					"Village",
					"VillageRoofs",
				},
			},
		},
	},
	RainbowVoidPrism = {
		groups = {
			PrismOrbit = { motion = "Spin", point = "OrbitPoint", parts = { "OrbitShapes" } },
		},
	},
	TropicalBeachCastle = {
		groups = {
			CastleCrab = {
				motion = "Bob",
				point = "CastleCrabPoint",
				parts = { "CastleCrabShell", "CastleCrabEyes" },
			},
		},
	},
}
-- File di Vector con più oggetti in fila lungo X, uno ogni spacing studs. I pezzi si chiamano
-- <Oggetto>_<Pezzo> e ogni oggetto diventa blender/<id zona><Oggetto>.rbxm, con la base sull'origine.
-- signs: il testo del pezzo <Oggetto>_SignPanel. groups: i pezzi che si muovono attorno al loro centro.
local KITS = {
	RainbowVoidProps = { spacing = 40 },
	TropicalBeachPlants = { spacing = 60 },
	TropicalBeachKiosks = {
		spacing = 60,
		signs = {
			SmoothieKiosk = "Smoothies",
			IceCreamKiosk = "IceCream",
			BoatKiosk = "Boats",
			TacoTruck = "Tacos",
		},
		groups = {
			SmoothieKiosk = { motion = "Spin", parts = { "Fruit", "FruitLeaves" } },
			IceCreamKiosk = { motion = "Spin", parts = { "Cone", "Scoops" } },
			TacoTruck = { motion = "Bob", parts = { "Taco", "TacoFilling" } },
		},
	},
	TropicalBeachSandProps = { spacing = 50 },
	TropicalBeachPromenadeProps = { spacing = 30 },
	TropicalBeachBuildings = { spacing = 130 },
	TropicalBeachSeaGiants = { spacing = 100 },
}
local SOUVENIR_FOLDER = "src/ReplicatedStorage/Assets/Souvenirs"

local function createRoot(parent, cframe)
	local root = Instance.new("Part")
	root.Name = "Root"
	setUpPart(root)
	root.CastShadow = false
	root.Transparency = 1
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = cframe
	root.Parent = parent
	parent.PrimaryPart = root
end

local function save(model, path)
	fs.writeFile(path, roblox.serializeModel({ model }))
	print(path)
end

-- Il pannello diventa un blocco normale: su una faccia sottilissima la scritta sfarfallerebbe.
local function replaceSignPanel(part, partInfo, textId, facesBack)
	local side = if facesBack then 1 else -1
	local size = toVector(partInfo.size)
	local board = Instance.new("Part")
	board.Name = "SignBoard"
	setUpPart(board)
	board.CastShadow = false
	board.Color = part.Color
	board.Size = Vector3.new(size.X, size.Y, size.Z + 0.4)
	board.CFrame = CFrame.new(part.CFrame.Position)
		* CFrame.new(0, 0, side * 0.1)
		* CFrame.Angles(0, if facesBack then 0 else math.pi, 0)
	board:SetAttribute("SignText", textId)
	board.Parent = part.Parent
	part:Destroy()
end

local function getBounds(info, names)
	local low, high
	for _, name in names do
		local center, half = toVector(info.parts[name].center), toVector(info.parts[name].size) / 2
		low = if low then low:Min(center - half) else center - half
		high = if high then high:Max(center + half) else center + half
	end
	return low, high
end

-- I pezzi di un file raggruppati per oggetto: { [oggetto] = { nome completo, ... } }.
local function groupByObject(parts)
	local objects = {}
	for name in parts do
		local objectId = string.match(name, "^(%w+)_")
		assert(objectId, `{name}: il nome deve essere Oggetto_Pezzo`)
		objects[objectId] = objects[objectId] or {}
		table.insert(objects[objectId], name)
	end
	return objects
end

local function addGroup(model, groupName, motion, pivot, parts, names)
	local groupModel = Instance.new("Model")
	groupModel.Name = groupName
	groupModel:SetAttribute("Motion", motion)
	groupModel:SetAttribute("MotionPhase", 0)
	groupModel.Parent = model
	createRoot(groupModel, CFrame.new(pivot))
	for _, name in names do
		parts[name].Parent = groupModel
	end
end

local zoneId = process.args[1]
assert(zoneId, "Uso: lune run scripts/prepara-zona <id zona>")

for modelId, setup in MODELS do
	if string.sub(modelId, 1, #zoneId) ~= zoneId then
		continue
	end
	local parts, info = importedModel.load(modelId)
	local model = Instance.new("Model")
	model.Name = modelId
	createRoot(model, CFrame.new())
	for name, part in parts do
		part.CastShadow = false
		part.Parent = model
		if name == "SignPanel" then
			replaceSignPanel(part, info.parts.SignPanel, setup.sign.textId, setup.sign.facesBack)
		end
	end
	for groupName, group in setup.groups do
		local pivot = toVector(info.points[group.point])
		addGroup(model, groupName, group.motion, pivot, parts, group.parts)
	end
	save(model, `blender/{modelId}.rbxm`)
end

for kitId, kit in KITS do
	if string.sub(kitId, 1, #zoneId) ~= zoneId then
		continue
	end
	local parts, info = importedModel.load(kitId)
	for objectId, names in groupByObject(parts) do
		local model = Instance.new("Model")
		model.Name = zoneId .. objectId
		createRoot(model, CFrame.new())
		local low, high = getBounds(info, names)
		local spot = math.round((low.X + high.X) / 2 / kit.spacing) * kit.spacing
		local offset = Vector3.new(-spot, 0, 0)
		for _, name in names do
			local part = parts[name]
			part.CFrame = CFrame.new(offset) * part.CFrame
			part.CastShadow = false
			part.Parent = model
		end
		local group = kit.groups and kit.groups[objectId]
		if group then
			local groupNames = {}
			for _, name in group.parts do
				table.insert(groupNames, `{objectId}_{name}`)
			end
			local groupLow, groupHigh = getBounds(info, groupNames)
			local pivot = (groupLow + groupHigh) / 2 + offset
			addGroup(model, "Moving", group.motion, pivot, parts, groupNames)
		end
		local panelName = `{objectId}_SignPanel`
		if parts[panelName] then
			replaceSignPanel(parts[panelName], info.parts[panelName], kit.signs[objectId], false)
		end
		save(model, `blender/{model.Name}.rbxm`)
	end
end

-- Ogni souvenir è un modello a sé, con il centro sull'origine.
local parts, info = importedModel.load(`{zoneId}Souvenirs`)
for toyId, names in groupByObject(parts) do
	local model = Instance.new("Model")
	model.Name = toyId
	createRoot(model, CFrame.new())
	local low, high = getBounds(info, names)
	local center = (low + high) / 2
	for _, name in names do
		parts[name].CFrame = CFrame.new(-center) * parts[name].CFrame
		parts[name].Parent = model
	end
	save(model, `{SOUVENIR_FOLDER}/{toyId}.rbxm`)
end
