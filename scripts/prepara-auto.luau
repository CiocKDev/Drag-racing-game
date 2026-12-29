-- Trasforma il modello importato in Studio in un'auto pronta per il gioco, come chiede AGENTS.md:
--   lune run scripts/prepara-auto Rusty
-- Legge build/<Id>-studio.rbxm (salvato da Studio) e build/<Id>.json (da esporta-auto.py), e scrive
-- src/ReplicatedStorage/Assets/Cars/<Id>.rbxm.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local CFrame, Color3, Vector3 = roblox.CFrame, roblox.Color3, roblox.Vector3
local Enum, Instance = roblox.Enum, roblox.Instance

local WHEEL_NAMES = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
local GLASS_TRANSPARENCY = 0.55
-- Studs di differenza accettati tra un pezzo importato e lo stesso pezzo in Blender.
local TOLERANCE = 0.05

local carId = assert(process.args[1], "Manca l'id dell'auto")
local info = serde.decode("json", fs.readFile(`build/{carId}.json`))

local function toVector(values)
	return Vector3.new(values[1], values[2], values[3])
end

local importedParts, partCount = {}, 0
for _, root in roblox.deserializeModel(fs.readFile(`build/{carId}-studio.rbxm`)) do
	local instances = root:GetDescendants()
	table.insert(instances, root)
	for _, instance in instances do
		if instance:IsA("MeshPart") then
			assert(info.parts[instance.Name], `Pezzo sconosciuto: {instance.Name}`)
			assert(not importedParts[instance.Name], `Pezzo doppio: {instance.Name}`)
			importedParts[instance.Name] = instance
			partCount += 1
		end
	end
end
for name in info.parts do
	assert(importedParts[name], `Manca il pezzo {name}`)
end

-- Studio può importare con un'altra scala, girato o lontano dall'origine: si confrontano le posizioni
-- con quelle di Blender per trovare la trasformazione che le rimette a posto.
local function getAverage(getPosition)
	local sum = Vector3.zero
	for name in info.parts do
		sum += getPosition(name)
	end
	return sum / partCount
end
local function getExpected(name)
	return toVector(info.parts[name].center)
end
local function getImported(name)
	return importedParts[name].CFrame.Position
end
local expectedAverage, importedAverage = getAverage(getExpected), getAverage(getImported)
local expectedSpread, importedSpread = 0, 0
for name in info.parts do
	expectedSpread += (getExpected(name) - expectedAverage).Magnitude
	importedSpread += (getImported(name) - importedAverage).Magnitude
end
local scale = expectedSpread / importedSpread

local bestError, bestTurn = math.huge, CFrame.new()
for quarter = 0, 3 do
	local turn = CFrame.Angles(0, quarter * math.pi / 2, 0)
	local worst = 0
	for name in info.parts do
		local position = turn * ((getImported(name) - importedAverage) * scale) + expectedAverage
		worst = math.max(worst, (position - getExpected(name)).Magnitude)
	end
	if worst < bestError then
		bestError, bestTurn = worst, turn
	end
end
assert(bestError < TOLERANCE, `I pezzi non combaciano con Blender: errore di {bestError} studs`)

local car = Instance.new("Model")
car.Name = carId

local function setUpPart(part)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Invisibile e grande quanto la carrozzeria: porta il pivot e i punti di riferimento.
local bodyCenter = getExpected("Body")
local root = Instance.new("Part")
root.Name = "Root"
setUpPart(root)
root.Transparency = 1
root.Size = toVector(info.parts.Body.size)
root.CFrame = CFrame.new(bodyCenter)
root.PivotOffset = CFrame.new(-bodyCenter)
root.Parent = car
car.PrimaryPart = root
for name, position in info.points do
	local point = Instance.new("Attachment")
	point.Name = name
	point.CFrame = CFrame.new(toVector(position) - bodyCenter)
	point.Parent = root
end

local upgrades = Instance.new("Folder")
upgrades.Name = "Upgrades"
upgrades.Parent = car

local function getDetail(detailName)
	local detail = upgrades:FindFirstChild(detailName)
	if not detail then
		detail = Instance.new("Model")
		detail.Name = detailName
		detail.Parent = upgrades
	end
	return detail
end

for name, part in importedParts do
	local partInfo = info.parts[name]
	local rotation = part.CFrame - part.CFrame.Position
	part:ClearAllChildren()
	setUpPart(part)
	part.CFrame = CFrame.new(getExpected(name)) * bestTurn * rotation
	part.Size *= scale
	part.Color = Color3.fromHex(partInfo.color)
	part.Material = if partInfo.isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = if name == "Glass" then GLASS_TRANSPARENCY else 0
	if name == "Body" or name == "Accent" then
		part:SetAttribute("PaintSlot", name)
	end
	for _, wheelName in WHEEL_NAMES do
		if string.find(name, wheelName, 1, true) then
			part:SetAttribute("Wheel", wheelName)
		end
	end
	if partInfo.isGlowing then
		-- Verso il basso: una luce in ogni direzione tingerebbe anche la carrozzeria.
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 150
		light.Color = part.Color
		light.Range = 8
		light.Brightness = 4
		light.Parent = part
	end
	local detailName = string.match(name, "^%a+Speed%d")
	part.Parent = if detailName then getDetail(detailName) else car
end

local path = `src/ReplicatedStorage/Assets/Cars/{carId}.rbxm`
fs.writeFile(path, roblox.serializeModel({ car }))
print(`{path}: {partCount} pezzi, scala {scale}, errore massimo {bestError} studs`)
