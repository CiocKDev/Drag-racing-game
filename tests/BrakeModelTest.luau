-- Controlla i modi di fermarsi in Assets/Brakes: misure, pivot e pezzi che CarRenderer si aspetta.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local CarMotion = require("../src/ReplicatedStorage/Shared/CarMotion")

local BRAKES_FOLDER = "src/ReplicatedStorage/Assets/Brakes"
-- Studs, dal punto in cui si lega alla coda (AGENTS.md, "Spazio e modelli").
local MAX_WIDTH = 6
local MAX_LENGTH = 9
local MAX_HEIGHT = 3
-- La coda è a 1,8 studs da terra: più in basso entrerebbe nell'asfalto.
local MAX_DEPTH = 1.8
-- Quanto può sporgere in avanti, dentro la coda.
local MAX_FRONT = 0.5
local TOLERANCE = 0.05

local function forEachBrake(check: (brake: any, carId: string) -> ())
	for _, fileName in fs.readDir(BRAKES_FOLDER) do
		local carId = string.match(fileName, "^(%w+)%.rbxm$")
		if carId then
			local roots = roblox.deserializeModel(fs.readFile(`{BRAKES_FOLDER}/{fileName}`))
			assert(#roots == 1 and roots[1].Name == carId, `{fileName}: serve un solo Model`)
			check(roots[1], carId)
		end
	end
end

-- Metà dell'ingombro di un pezzo lungo un asse del mondo ("X", "Y" o "Z").
local function getReach(part: any, axis: string): number
	local cframe, size = part.CFrame, part.Size
	return (
		math.abs(cframe.RightVector[axis]) * size.X
		+ math.abs(cframe.UpVector[axis]) * size.Y
		+ math.abs(cframe.LookVector[axis]) * size.Z
	) / 2
end

return {
	["ogni modo di fermarsi è di un'auto esistente e si lega alla coda"] = function()
		forEachBrake(function(brake, carId)
			assert(CarConfig.CARS[carId], carId)
			local primary = brake.PrimaryPart
			assert(primary, `{carId}: manca PrimaryPart`)
			local pivot = primary.CFrame * primary.PivotOffset
			assert(pivot.Position.Magnitude < 0.01, `{carId}: il pivot non è sull'attacco`)
		end)
	end,

	["non copre l'auto e non entra nell'asfalto, nemmeno mentre pulsa"] = function()
		forEachBrake(function(brake, carId)
			for _, part in brake:GetDescendants() do
				if part:IsA("BasePart") then
					local name = `{carId}: {part.Name}`
					local position = part.CFrame.Position
					local growth = if part:GetAttribute("Pulse") then CarMotion.MAX_PULSE else 1
					local x, y, z =
						getReach(part, "X") * growth,
						getReach(part, "Y") * growth,
						getReach(part, "Z") * growth
					assert(math.abs(position.X) + x <= MAX_WIDTH / 2 + TOLERANCE, name)
					assert(position.Y + y <= MAX_HEIGHT + TOLERANCE, name)
					assert(position.Y - y >= -MAX_DEPTH - TOLERANCE, name)
					assert(position.Z + z <= MAX_LENGTH + TOLERANCE, name)
					assert(position.Z - z >= -MAX_FRONT - TOLERANCE, name)
				end
			end
		end)
	end,

	["i pezzi sono fermi, senza collisioni e senza script"] = function()
		forEachBrake(function(brake, carId)
			local partCount = 0
			for _, instance in brake:GetDescendants() do
				assert(not instance:IsA("LuaSourceContainer"), carId)
				if instance:IsA("BasePart") then
					local name = `{carId}: {instance.Name}`
					partCount += 1
					assert(instance.Anchored and not instance.CanCollide, name)
					assert(not instance.CanQuery and not instance.CanTouch, name)
				end
			end
			assert(partCount > 0, carId)
		end)
	end,
}
