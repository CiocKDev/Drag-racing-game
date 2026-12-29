-- Controlla i modelli delle auto in Assets/Cars: tutto ciò che CarRenderer e AGENTS.md si aspettano.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")

local CARS_FOLDER = "src/ReplicatedStorage/Assets/Cars"
local WHEEL_NAMES = { "WheelFL", "WheelFR", "WheelRL", "WheelRR" }
local POINT_NAMES = { "DriverSeat", "TrailLeft", "TrailRight", "ExhaustLeft", "ExhaustRight" }

local function forEachCar(check: (car: any, carId: string) -> ())
	for _, fileName in fs.readDir(CARS_FOLDER) do
		local carId = string.match(fileName, "^(%w+)%.rbxm$")
		if carId then
			local roots = roblox.deserializeModel(fs.readFile(`{CARS_FOLDER}/{fileName}`))
			assert(#roots == 1 and roots[1].Name == carId, `{fileName}: serve un solo Model`)
			check(roots[1], carId)
		end
	end
end

return {
	["ogni modello è di un'auto esistente, con Root, ruote e punti di riferimento"] = function()
		forEachCar(function(car, carId)
			assert(CarConfig.CARS[carId], carId)
			local root = car.PrimaryPart
			assert(root and root.Name == "Root", carId)
			local pivot = root.CFrame * root.PivotOffset
			assert(pivot.Position.Magnitude < 0.01, `{carId}: il pivot non è al centro, a terra`)
			for _, name in POINT_NAMES do
				assert(root:FindFirstChild(name), `{carId}: manca {name}`)
			end
			for _, name in WHEEL_NAMES do
				local wheel = car:FindFirstChild(name)
				assert(wheel, `{carId}: manca {name}`)
				local position = wheel.CFrame.Position
				assert((position.X < 0) == (string.sub(name, 7) == "L"), `{carId}: {name}`)
				assert((position.Z < 0) == (string.sub(name, 6, 6) == "F"), `{carId}: {name}`)
				assert(math.abs(position.Y - wheel.Size.Y / 2) < 0.05, `{carId}: {name} non tocca`)
			end
		end)
	end,

	["ogni livello di ogni potenziamento ha il suo dettaglio, mai verniciato"] = function()
		forEachCar(function(car, carId)
			local names =
				UpgradeConfig.getDetailNames({ BaseSpeed = 4, StartSpeed = 4, ShiftSpeed = 4 })
			assert(#car.Upgrades:GetChildren() == #names, carId)
			for _, name in names do
				local detail = car.Upgrades:FindFirstChild(name)
				assert(detail and #detail:GetChildren() > 0, `{carId}: manca {name}`)
				for _, part in detail:GetDescendants() do
					assert(not part:GetAttribute("PaintSlot"), `{carId}: {name} si vernicia`)
				end
			end
		end)
	end,

	["i pezzi sono fermi, senza collisioni e senza script; i due colori si verniciano"] = function()
		forEachCar(function(car, carId)
			local slots = {}
			for _, instance in car:GetDescendants() do
				assert(not instance:IsA("LuaSourceContainer"), carId)
				if instance:IsA("BasePart") then
					local name = `{carId}: {instance.Name}`
					assert(instance.Anchored, name)
					assert(not instance.CanCollide, name)
					assert(not instance.CanQuery and not instance.CanTouch, name)
					slots[instance:GetAttribute("PaintSlot") or ""] = true
				end
			end
			assert(slots.Body and slots.Accent, carId)
		end)
	end,
}
