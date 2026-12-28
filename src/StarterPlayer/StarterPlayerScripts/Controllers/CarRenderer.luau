--!strict
-- Disegna l'auto: un modello ancorato, senza fisica, spostato via CFrame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local GLASS_COLOR = Color3.fromRGB(190, 215, 225)
local WHEEL_COLOR = Color3.fromRGB(35, 35, 35)
-- Quanto la carrozzeria a blocchi scende sotto il centro delle ruote.
local WHEEL_ARCH_HEIGHT = 0.2
local BURNED_SMOKE_SECONDS = 2
-- Attributo delle parti che si verniciano: dice quale dei due colori della vernice prendono.
local PAINT_ATTRIBUTE = "PaintSlot"
local BODY_SLOT = "Body"
local ACCENT_SLOT = "Accent"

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

local function createWheel(car: Model, name: string, position: Vector3, diameter: number)
	local size = Vector3.new(1, diameter, diameter)
	local wheel = createPart(car, name, size, position, WHEEL_COLOR)
	-- Il cilindro di Roblox ha già l'asse su X, come una ruota.
	wheel.Shape = Enum.PartType.Cylinder
end

-- L'auto provvisoria a blocchi, con i nomi e il pivot descritti in AGENTS.md.
local function buildBlocks(carData: Types.CarData): Model
	local blocks = carData.blocks
	local bodyColor = Color3.fromHex(carData.colorHex)
	local accentColor = Color3.fromHex(blocks.accentHex)
	local wheelRadius = blocks.wheelDiameter / 2
	local rootHeight = wheelRadius - WHEEL_ARCH_HEIGHT + blocks.height / 2
	local roofHeight = rootHeight + blocks.height / 2

	local car = Instance.new("Model")
	local rootSize = Vector3.new(blocks.width, blocks.height, blocks.length)
	local root = createPart(car, "Root", rootSize, Vector3.new(0, rootHeight, 0), bodyColor)
	-- Pivot al centro, a livello dell'asfalto.
	root.PivotOffset = CFrame.new(0, -rootHeight, 0)
	car.PrimaryPart = root
	root:SetAttribute(PAINT_ATTRIBUTE, BODY_SLOT)

	createPart(
		car,
		"Cabin",
		Vector3.new(blocks.width - 1, blocks.cabinHeight, blocks.cabinLength),
		Vector3.new(0, roofHeight + blocks.cabinHeight / 2, blocks.cabinOffset),
		GLASS_COLOR
	)
	-- Striscia sul cofano, nel secondo colore dell'auto.
	local hoodLength = blocks.length / 2 + blocks.cabinOffset - blocks.cabinLength / 2
	local stripe = createPart(
		car,
		"Stripe",
		Vector3.new(blocks.width / 3, 0.1, hoodLength),
		Vector3.new(0, roofHeight + 0.05, (hoodLength - blocks.length) / 2),
		accentColor
	)
	stripe:SetAttribute(PAINT_ATTRIBUTE, ACCENT_SLOT)
	if blocks.spoilerHeight > 0 then
		local backZ = blocks.length / 2 - 0.8
		local wingHeight = roofHeight + blocks.spoilerHeight
		local wing = createPart(
			car,
			"SpoilerWing",
			Vector3.new(blocks.width, 0.3, 1.6),
			Vector3.new(0, wingHeight, backZ),
			accentColor
		)
		wing:SetAttribute(PAINT_ATTRIBUTE, ACCENT_SLOT)
		local post = createPart(
			car,
			"SpoilerPost",
			Vector3.new(blocks.width / 2, blocks.spoilerHeight, 0.4),
			Vector3.new(0, roofHeight + blocks.spoilerHeight / 2, backZ),
			bodyColor
		)
		post:SetAttribute(PAINT_ATTRIBUTE, BODY_SLOT)
	end

	local wheelX, wheelZ = blocks.width / 2, blocks.length * 0.32
	createWheel(car, "WheelFL", Vector3.new(-wheelX, wheelRadius, -wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelFR", Vector3.new(wheelX, wheelRadius, -wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelRL", Vector3.new(-wheelX, wheelRadius, wheelZ), blocks.wheelDiameter)
	createWheel(car, "WheelRR", Vector3.new(wheelX, wheelRadius, wheelZ), blocks.wheelDiameter)
	return car
end

local function applyPaint(car: Model, paint: Types.PaintData)
	for _, descendant in car:GetDescendants() do
		if descendant:IsA("BasePart") then
			local slot = descendant:GetAttribute(PAINT_ATTRIBUTE)
			if slot == BODY_SLOT then
				descendant.Color = Color3.fromHex(paint.bodyHex)
			elseif slot == ACCENT_SLOT then
				descendant.Color = Color3.fromHex(paint.accentHex)
				if paint.isGlowing then
					descendant.Material = Enum.Material.Neon
				end
			end
		end
	end
end

-- L'auto con il pivot all'origine, non ancora nel mondo: il suo modello, o i blocchi se non c'è.
-- paintId vuoto lascia il colore originale.
function CarRenderer.build(carData: Types.CarData, paintId: string): Model
	local asset = ReplicatedStorage.Assets.Cars:FindFirstChild(carData.id)
	local car = if asset and asset:IsA("Model") then asset:Clone() else buildBlocks(carData)
	car.Name = carData.id
	local paint = SouvenirConfig.getPaint(paintId)
	if paint then
		applyPaint(car, paint)
	end
	car:PivotTo(CFrame.identity)
	return car
end

-- L'auto al via, nella sua corsia.
function CarRenderer.create(carData: Types.CarData, lane: number, paintId: string): Model
	local car = CarRenderer.build(carData, paintId)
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
	local root = car.PrimaryPart
	if not root then
		return
	end
	local hood = Instance.new("Attachment")
	hood.Name = "HoodSmoke"
	hood.Position = Vector3.new(0, root.Size.Y / 2, -root.Size.Z / 2 + 1.5)
	hood.Parent = root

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
