-- Controlla i modelli ai lati della strada in Assets/ZoneModules: ciò che ZoneScenery e AGENTS.md si
-- aspettano, e che la strada resti libera e leggibile.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local SceneryMotion = require("../src/ReplicatedStorage/Shared/SceneryMotion")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local FOLDER = "src/ReplicatedStorage/Assets/ZoneModules"
local MODULE_STUDS = 300
-- Fin qui dal centro ci sono strada e paletti; sotto CLEAR_HEIGHT passano auto e telecamera.
local CLEAR_HALF_WIDTH = 38
local CLEAR_HEIGHT = 40
-- Se ne vedono 15 insieme: oltre, i telefoni non reggono.
local MAX_PARTS = 300
-- I soli modelli che scavalcano la strada: il loro passaggio si controlla in Blender.
local OVER_ROAD = {
	NeonCityCrane = true,
	NeonCityGate = true,
	TropicalBeachWave = true,
	-- Sta nell'ultimo modulo, dove nessuna auto entra.
	RainbowVoidMonument = true,
}

local function isOverRoadModel(part: any): boolean
	local parent = part.Parent
	while parent do
		if OVER_ROAD[parent.Name] then
			return true
		end
		parent = parent.Parent
	end
	return false
end

local function forEachModule(check: (model: any, name: string) -> ())
	local count = 0
	for _, fileName in fs.readDir(FOLDER) do
		local name = string.match(fileName, "^(%w+)%.rbxm$")
		if name then
			local roots = roblox.deserializeModel(fs.readFile(`{FOLDER}/{fileName}`))
			assert(#roots == 1 and roots[1].Name == name, `{fileName}: serve un solo Model`)
			check(roots[1], name)
			count += 1
		end
	end
	assert(count > 0, "Nessun modulo")
end

-- I limiti di un pezzo anche se è inclinato.
local function getBounds(part: any): (any, any)
	local cframe, half = part.CFrame, part.Size / 2
	local right, up, back = cframe.RightVector, cframe.UpVector, cframe.LookVector
	local extent = roblox.Vector3.new(
		math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(back.X) * half.Z,
		math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(back.Y) * half.Z,
		math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(back.Z) * half.Z
	)
	return cframe.Position - extent, cframe.Position + extent
end

return {
	["ogni zona con i suoi moduli ha anche la striscia per le viste dall'alto"] = function()
		for _, zone in ZoneConfig.ZONES do
			if zone.modules then
				local path = `src/ReplicatedStorage/Assets/MapLOD/{zone.id}.rbxm`
				assert(fs.isFile(path), `manca {path}`)
				local strip = roblox.deserializeModel(fs.readFile(path))[1]
				assert(strip.Name == zone.id and strip.PrimaryPart, zone.id)
				local length = zone.length / ZoneConfig.MODULE_LENGTH * MODULE_STUDS
				assert(strip:GetAttribute("LengthStuds") == length, `{zone.id}: lunghezza`)
			end
		end
	end,

	["ogni modulo scritto in ZoneConfig ha il suo modello"] = function()
		for _, zone in ZoneConfig.ZONES do
			for _, name in zone.modules or {} do
				assert(string.sub(name, 1, #zone.id) == zone.id, `{name} non è di {zone.id}`)
				assert(fs.isFile(`{FOLDER}/{name}.rbxm`), `manca {name}`)
			end
		end
	end,

	["i moduli partono dall'origine, sono lunghi quanto un tratto e non hanno script"] = function()
		forEachModule(function(model, name)
			local root = model.PrimaryPart
			assert(root and root.CFrame.Position.Magnitude < 0.01, `{name}: pivot spostato`)
			assert(model:GetAttribute("LengthStuds") == MODULE_STUDS, name)
			local partCount = 0
			for _, instance in model:GetDescendants() do
				assert(not instance:IsA("LuaSourceContainer"), name)
				if instance:IsA("BasePart") then
					partCount += 1
					assert(instance.Anchored and not instance.CanCollide, `{name}: {instance.Name}`)
					assert(
						not instance.CanQuery and not instance.CanTouch,
						`{name}: {instance.Name}`
					)
				end
			end
			assert(partCount <= MAX_PARTS, `{name}: {partCount} pezzi`)
		end)
	end,

	["niente invade la strada o esce dal modulo"] = function()
		forEachModule(function(model, name)
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "Root" and not isOverRoadModel(part) then
					local low, high = getBounds(part)
					local isOverRoad = low.X < CLEAR_HALF_WIDTH and high.X > -CLEAR_HALF_WIDTH
					assert(
						not isOverRoad or low.Y > CLEAR_HEIGHT,
						`{name}: {part.Name} sulla strada`
					)
					assert(low.Z > -MODULE_STUDS - 30 and high.Z < 30, `{name}: {part.Name} fuori`)
				end
			end
		end)
	end,

	["i pezzi di Vector sono già caricati su Roblox"] = function()
		forEachModule(function(model, name)
			for _, part in model:GetDescendants() do
				if part:IsA("MeshPart") then
					assert(part.MeshId ~= "", `{name}: {part.Name} senza forma`)
				end
			end
		end)
	end,

	["movimenti e insegne dei modelli esistono"] = function()
		forEachModule(function(model, name)
			for _, instance in model:GetDescendants() do
				local motion = instance:GetAttribute("Motion")
				assert(not motion or SceneryMotion.isKnown(motion), `{name}: {motion}`)
				local signText = instance:GetAttribute("SignText")
				assert(not signText or Texts.SCENERY_SIGNS[signText], `{name}: {signText}`)
			end
		end)
	end,
}
