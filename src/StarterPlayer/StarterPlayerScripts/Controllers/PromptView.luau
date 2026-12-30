--!strict
-- Il tasto che compare vicino a un'auto del garage, con lo stile del gioco al posto di quello di Roblox.
-- Si preme con la tastiera, con il controller o toccandolo; se va tenuto premuto si riempie.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIElements = require(script.Parent.UIElements)

local COLORS = UIElements.COLORS
local VIEW_SIZE = UDim2.fromScale(7, 2.2)
local VIEW_OFFSET = Vector3.new(0, 1.5, 0)
local GAMEPAD_NAMES: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
}

local PromptView = {}

local function getKeyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "👆"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD_NAMES[prompt.GamepadKeyCode] or prompt.GamepadKeyCode.Name
	end
	return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
end

local function onPromptShown(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Prompt"
	billboard.Size = VIEW_SIZE
	billboard.StudsOffsetWorldSpace = VIEW_OFFSET
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Active = true
	billboard.ResetOnSpawn = false
	billboard.Adornee = prompt.Parent :: Attachment

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(0.94, 0.86)
	button.BackgroundColor3 = COLORS.Base
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = billboard
	UIElements.addCorner(button, 0.25)
	UIElements.addBorder(button, COLORS.Garage)

	-- Quanto si è tenuto premuto.
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = COLORS.Garage
	fill.BorderSizePixel = 0
	fill.Parent = button
	UIElements.addCorner(fill, 0.25)

	local key = Instance.new("Frame")
	key.Name = "Key"
	key.AnchorPoint = Vector2.new(0, 0.5)
	key.Position = UDim2.fromScale(0.04, 0.5)
	key.Size = UDim2.fromScale(0.7, 0.7)
	key.SizeConstraint = Enum.SizeConstraint.RelativeYY
	key.BackgroundColor3 = COLORS.Garage
	key.Parent = button
	UIElements.addCorner(key, 0.25)
	UIElements.addBorder(key, COLORS.Line)
	UIElements.createLabel(key, "Text", UDim2.fromScale(0.5, 0.1), UDim2.fromScale(0.8, 0.8)).Text =
		getKeyText(prompt, inputType)

	local actionLabel = UIElements.createLabel(
		button,
		"Action",
		UDim2.fromScale(0.62, 0.1),
		UDim2.fromScale(0.66, 0.48)
	)
	local objectLabel = UIElements.createLabel(
		button,
		"Object",
		UDim2.fromScale(0.62, 0.58),
		UDim2.fromScale(0.66, 0.3)
	)
	objectLabel.TextColor3 = COLORS.Muted
	local function draw()
		actionLabel.Text = prompt.ActionText
		objectLabel.Text = prompt.ObjectText
	end
	draw()

	local fillTween: Tween? = nil
	local function setFill(size: number, seconds: number)
		if fillTween then
			fillTween:Cancel()
		end
		local tween = TweenService:Create(
			fill,
			TweenInfo.new(seconds, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(size, 1) }
		)
		fillTween = tween
		tween:Play()
	end

	local isHeld = false
	local function hold(input: InputObject)
		local isPress = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if isPress and not isHeld then
			isHeld = true
			prompt:InputHoldBegin()
		end
	end
	local function release()
		if isHeld then
			isHeld = false
			prompt:InputHoldEnd()
		end
	end
	button.InputBegan:Connect(hold)
	button.InputEnded:Connect(release)

	local connections = {
		prompt.Changed:Connect(draw),
		prompt.PromptButtonHoldBegan:Connect(function()
			setFill(1, prompt.HoldDuration)
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			setFill(0, 0.15)
		end),
	}
	prompt.PromptHidden:Once(function()
		release()
		for _, connection in connections do
			connection:Disconnect()
		end
		billboard:Destroy()
	end)
	billboard.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function PromptView.start()
	ProximityPromptService.PromptShown:Connect(onPromptShown)
end

return PromptView
