--!strict
-- Interfaccia della corsa: semaforo, giudizio, distanza e tempo rimasto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local LIGHT_OFF_COLOR = Color3.fromRGB(55, 55, 55)
local YELLOW_COLOR = Color3.fromRGB(255, 200, 0)
local GREEN_COLOR = Color3.fromRGB(40, 230, 80)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

local JUDGMENT_COLORS: { [Types.Judgment]: Color3 } = {
	Perfect = Color3.fromRGB(255, 205, 50),
	Great = Color3.fromRGB(70, 225, 95),
	Good = Color3.fromRGB(90, 195, 255),
	Bad = Color3.fromRGB(255, 75, 70),
}

local distanceLabel: TextLabel
local timeLabel: TextLabel
local messageLabel: TextLabel
local trafficLight: Frame
local yellowLights: { Frame } = {}
local greenLight: Frame

local UIController = {}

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

function UIController.setTrafficLight(litYellowCount: number, isGreen: boolean)
	for index, light in yellowLights do
		light.BackgroundColor3 = if index <= litYellowCount then YELLOW_COLOR else LIGHT_OFF_COLOR
	end
	greenLight.BackgroundColor3 = if isGreen then GREEN_COLOR else LIGHT_OFF_COLOR
end

function UIController.setTrafficLightVisible(isVisible: boolean)
	trafficLight.Visible = isVisible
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
	local text = Texts.JUDGMENTS[startResult.judgment]
	if startResult.isBurned then
		text = Texts.BURNED_START
	elseif startResult.isAutomatic then
		text = Texts.AUTOMATIC_START
	end
	messageLabel.Text = text
	messageLabel.TextColor3 = JUDGMENT_COLORS[startResult.judgment]
end

function UIController.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local screen = Instance.new("ScreenGui")
	screen.Name = "RaceGui"
	screen.ResetOnSpawn = false

	distanceLabel =
		createLabel(screen, "Distance", UDim2.fromScale(0.5, 0.02), UDim2.fromScale(0.5, 0.16))
	timeLabel = createLabel(screen, "Time", UDim2.fromScale(0.9, 0.03), UDim2.fromScale(0.16, 0.08))
	messageLabel =
		createLabel(screen, "Message", UDim2.fromScale(0.5, 0.35), UDim2.fromScale(0.8, 0.12))
	createTrafficLight(screen)

	screen.Parent = playerGui
end

return UIController
