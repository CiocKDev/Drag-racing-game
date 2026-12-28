--!strict
-- Disegna l'auto: un modello ancorato, senza fisica, spostato via CFrame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Types = require(ReplicatedStorage.Shared.Types)

local ROOT_SIZE = Vector3.new(6, 2, 12)
local ROOT_HEIGHT = 2
local WHEEL_DIAMETER = 2.4
local BURNED_SMOKE_SECONDS = 2

local CarRenderer = {}

local function createPart(
	car: Model,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.Position = position
	part.Color = color
	part.Parent = car
	return part
end

-- Crea l'auto provvisoria a blocchi, con i nomi e il pivot descritti in AGENTS.md.
function CarRenderer.create(carData: Types.CarData, lane: number): Model
	local car = Instance.new("Model")
	car.Name = carData.id

	local bodyColor = Color3.fromHex(carData.colorHex)
	local root = createPart(car, "Root", ROOT_SIZE, Vector3.new(0, ROOT_HEIGHT, 0), bodyColor)
	-- Pivot al centro, a livello dell'asfalto.
	root.PivotOffset = CFrame.new(0, -ROOT_HEIGHT, 0)
	car.PrimaryPart = root

	createPart(
		car,
		"Cabin",
		Vector3.new(5, 1.8, 5.5),
		Vector3.new(0, ROOT_HEIGHT + 1.9, 1),
		Color3.fromRGB(190, 215, 225)
	)

	local wheelPositions: { [string]: Vector3 } = {
		WheelFL = Vector3.new(-3, WHEEL_DIAMETER / 2, -3.8),
		WheelFR = Vector3.new(3, WHEEL_DIAMETER / 2, -3.8),
		WheelRL = Vector3.new(-3, WHEEL_DIAMETER / 2, 3.8),
		WheelRR = Vector3.new(3, WHEEL_DIAMETER / 2, 3.8),
	}
	for name, position in wheelPositions do
		local wheel = createPart(
			car,
			name,
			Vector3.new(1, WHEEL_DIAMETER, WHEEL_DIAMETER),
			position,
			Color3.fromRGB(35, 35, 35)
		)
		-- Il cilindro di Roblox ha già l'asse su X, come una ruota.
		wheel.Shape = Enum.PartType.Cylinder
	end

	car:PivotTo(CFrame.new(RaceMath.getLaneX(lane), 0, RaceMath.getRoadZ(0)))
	car.Parent = workspace
	return car
end

-- L'auto resta nella sua corsia.
function CarRenderer.setDistance(car: Model, distance: number)
	car:PivotTo(CFrame.new(car:GetPivot().X, 0, RaceMath.getRoadZ(distance)))
end

-- Fumo dal cofano per la partenza bruciata.
function CarRenderer.playBurnedStart(car: Model)
	local hood = Instance.new("Attachment")
	hood.Name = "HoodSmoke"
	hood.Position = Vector3.new(0, ROOT_SIZE.Y / 2, -ROOT_SIZE.Z / 2 + 1.5)
	hood.Parent = car.PrimaryPart

	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(45, 45, 45))
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Size = NumberSequence.new(3, 10)
	smoke.Lifetime = NumberRange.new(0.6, 1.1)
	smoke.Speed = NumberRange.new(10, 14)
	smoke.SpreadAngle = Vector2.new(20, 20)
	smoke.Rate = 40
	smoke.Parent = hood

	task.delay(BURNED_SMOKE_SECONDS, function()
		hood:Destroy()
	end)
end

return CarRenderer
