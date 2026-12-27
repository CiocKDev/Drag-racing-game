--!strict
-- Interfaccia della corsa: semaforo, carica del motore, rarità, distanza e tempo rimasto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local LIGHT_OFF_COLOR = Color3.fromRGB(55, 55, 55)
local YELLOW_COLOR = Color3.fromRGB(255, 200, 0)
local GREEN_COLOR = Color3.fromRGB(40, 230, 80)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

local FAILED_COLOR = Color3.fromRGB(255, 75, 70)
local CHARGE_FAR_COLOR = Color3.fromRGB(60, 70, 110)
local CHARGE_NEAR_COLOR = Color3.fromRGB(70, 225, 95)
local CHARGE_IDEAL_COLOR = Color3.fromRGB(255, 225, 60)

local distanceLabel: TextLabel
local timeLabel: TextLabel
local rarityLabel: TextLabel
local messageLabel: TextLabel
local trafficLight: Frame
local yellowLights: { Frame } = {}
local greenLight: Frame
local chargeBar: Frame
local chargeNeedle: Frame

local UIController = {}

local function getRarityColor(rarity: number): Color3
	local color = TEXT_COLOR
	for _, tier in RaceConfig.RARITY_TIERS do
		if rarity >= tier.minRarity then
			color = Color3.fromHex(tier.colorHex)
		end
	end
	return color
end

local function createLabel(parent: Instance, name: string, position: UDim2, size: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = TEXT_COLOR
	label.Text = ""
	label.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = label
	return label
end

local function createLight(parent: Instance, order: number): Frame
	local light = Instance.new("Frame")
	light.Name = `Light{order}`
	light.LayoutOrder = order
	light.Size = UDim2.fromScale(0.8, 0.8)
	light.SizeConstraint = Enum.SizeConstraint.RelativeYY
	light.BackgroundColor3 = LIGHT_OFF_COLOR
	light.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = light
	return light
end

local function createTrafficLight(parent: Instance)
	local lightCount = RaceConfig.YELLOW_LIGHT_COUNT + 1

	trafficLight = Instance.new("Frame")
	trafficLight.Name = "TrafficLight"
	trafficLight.AnchorPoint = Vector2.new(0.5, 0)
	trafficLight.Position = UDim2.fromScale(0.5, 0.2)
	trafficLight.Size = UDim2.fromScale(0.12 * lightCount, 0.12)
	trafficLight.SizeConstraint = Enum.SizeConstraint.RelativeYY
	trafficLight.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	trafficLight.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = trafficLight

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = trafficLight

	for index = 1, RaceConfig.YELLOW_LIGHT_COUNT do
		table.insert(yellowLights, createLight(trafficLight, index))
	end
	greenLight = createLight(trafficLight, lightCount)
end

-- Barra della carica: più il colore è caldo, più ci si avvicina al momento esatto.
-- La lancetta mostra quanto si è tenuto premuto.
local function createChargeBar(parent: Instance)
	chargeBar = Instance.new("Frame")
	chargeBar.Name = "ChargeBar"
	chargeBar.AnchorPoint = Vector2.new(0.5, 1)
	chargeBar.Position = UDim2.fromScale(0.5, 0.94)
	chargeBar.Size = UDim2.fromScale(0.4, 0.06)
	chargeBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	chargeBar.BorderSizePixel = 0
	chargeBar.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Parent = chargeBar

	local ideal = RaceConfig.IDEAL_HOLD_SECONDS / RaceConfig.BURN_HOLD_SECONDS
	local range = RaceConfig.HOLD_RANGE_SECONDS / RaceConfig.BURN_HOLD_SECONDS
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, CHARGE_FAR_COLOR),
		ColorSequenceKeypoint.new(ideal - range, CHARGE_FAR_COLOR),
		ColorSequenceKeypoint.new(ideal - range * 0.3, CHARGE_NEAR_COLOR),
		ColorSequenceKeypoint.new(ideal, CHARGE_IDEAL_COLOR),
		ColorSequenceKeypoint.new(ideal + range * 0.3, CHARGE_NEAR_COLOR),
		ColorSequenceKeypoint.new(1, FAILED_COLOR),
	})
	gradient.Parent = chargeBar

	chargeNeedle = Instance.new("Frame")
	chargeNeedle.Name = "Needle"
	chargeNeedle.ZIndex = 2
	chargeNeedle.AnchorPoint = Vector2.new(0.5, 0.5)
	chargeNeedle.Position = UDim2.fromScale(0, 0.5)
	chargeNeedle.Size = UDim2.new(0, 4, 1.6, 0)
	chargeNeedle.BackgroundColor3 = TEXT_COLOR
	chargeNeedle.BorderSizePixel = 0
	chargeNeedle.Parent = chargeBar

	local needleStroke = Instance.new("UIStroke")
	needleStroke.Thickness = 2
	needleStroke.Parent = chargeNeedle
end

function UIController.setCharge(holdSeconds: number)
	local fraction = math.clamp(holdSeconds / RaceConfig.BURN_HOLD_SECONDS, 0, 1)
	chargeNeedle.Position = UDim2.fromScale(fraction, 0.5)
end

-- Semaforo e barra servono solo alla partenza.
function UIController.setStartVisible(isVisible: boolean)
	trafficLight.Visible = isVisible
	chargeBar.Visible = isVisible
end

function UIController.setTrafficLight(litYellowCount: number, isGreen: boolean)
	for index, light in yellowLights do
		light.BackgroundColor3 = if index <= litYellowCount then YELLOW_COLOR else LIGHT_OFF_COLOR
	end
	greenLight.BackgroundColor3 = if isGreen then GREEN_COLOR else LIGHT_OFF_COLOR
end

function UIController.setDistance(distance: number)
	distanceLabel.Text = Texts.formatDistance(distance)
end

function UIController.setTimeLeft(secondsLeft: number)
	timeLabel.Text = Texts.formatTimeLeft(secondsLeft)
end

function UIController.showMessage(text: string)
	messageLabel.Text = text
	messageLabel.TextColor3 = TEXT_COLOR
end

function UIController.showStartResult(startResult: Types.StartResult)
	if startResult.hasStarted then
		local text = Texts.formatRarity(startResult.rarity)
		local color = getRarityColor(startResult.rarity)
		messageLabel.Text = text
		messageLabel.TextColor3 = color
		-- La rarità resta visibile per tutta la corsa, sotto il tempo.
		rarityLabel.Text = text
		rarityLabel.TextColor3 = color
	else
		messageLabel.Text = if startResult.isBurned then Texts.BURNED_START else Texts.MISSED_START
		messageLabel.TextColor3 = FAILED_COLOR
	end
end

function UIController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "RaceGui"
	screen.ResetOnSpawn = false

	distanceLabel =
		createLabel(screen, "Distance", UDim2.fromScale(0.5, 0.02), UDim2.fromScale(0.5, 0.16))
	timeLabel = createLabel(screen, "Time", UDim2.fromScale(0.9, 0.03), UDim2.fromScale(0.16, 0.08))
	rarityLabel =
		createLabel(screen, "Rarity", UDim2.fromScale(0.85, 0.12), UDim2.fromScale(0.28, 0.06))
	messageLabel =
		createLabel(screen, "Message", UDim2.fromScale(0.5, 0.35), UDim2.fromScale(0.8, 0.12))
	createTrafficLight(screen)
	createChargeBar(screen)

	screen.Parent = playerGui
end

return UIController
