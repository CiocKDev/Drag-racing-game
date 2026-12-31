-- Trasforma il modello importato in Studio in un'auto pronta per il gioco, come chiede AGENTS.md:
--   lune run scripts/prepara-auto Rusty
-- Legge build/<Id>-studio.rbxm (salvato da Studio) e build/<Id>.json (da esporta-auto.py), e scrive
-- src/ReplicatedStorage/Assets/Cars/<Id>.rbxm.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local importedModel = require("./modello-importato")

local CFrame = roblox.CFrame
local Enum, Instance = roblox.Enum, roblox.Instance

local setUpPart, toVector = importedModel.setUpPart, importedModel.toVector

local WHEEL_NAMES = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
local GLASS_TRANSPARENCY = 0.55

local carId = assert(process.args[1], "Manca l'id dell'auto")
local importedParts, info = importedModel.load(carId)

local car = Instance.new("Model")
car.Name = carId

-- Invisibile e grande quanto la carrozzeria: porta il pivot e i punti di riferimento.
local bodyCenter = toVector(info.parts.Body.center)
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
	part.Transparency = if name == "Glass" or partInfo.isSeeThrough then GLASS_TRANSPARENCY else 0
	-- Neon sotto la scocca e fiammelle sono luminosi su ogni auto, anche se nel file di Blender non è scritto.
	local isUnderglow = name == "BaseSpeed4"
	if isUnderglow or string.find(name, "^StartSpeed4") then
		part.Material = Enum.Material.Neon
	end
	if name == "Body" or name == "Accent" then
		part:SetAttribute("PaintSlot", name)
	end
	for _, wheelName in WHEEL_NAMES do
		if string.find(name, wheelName, 1, true) then
			part:SetAttribute("Wheel", wheelName)
		end
	end
	importedModel.setPulse(part, name)
	if partInfo.isGlowing or isUnderglow then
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
print(path)
