--!strict
-- Scritte, pulsanti e insegne con lo stile del gioco.

local TEXT_COLOR = Color3.fromRGB(255, 255, 255)

local UIElements = {}

-- La posizione è il centro in alto della scritta.
function UIElements.createLabel(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2
): TextLabel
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

function UIElements.addCorner(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

-- La posizione è il centro in alto del pulsante.
function UIElements.createButton(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	text: string
): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = color
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = TEXT_COLOR
	button.Text = text
	button.Parent = parent
	UIElements.addCorner(button, 0.25)
	return button
end

-- Scritta grande su una faccia di un blocco della lobby; subtitle, se c'è, sta sotto in piccolo.
function UIElements.createSign(
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	subtitle: string?
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.LightInfluence = 0
	gui.Parent = part
	local textHeight = if subtitle then 0.55 else 0.9
	local label = UIElements.createLabel(
		gui,
		"Text",
		UDim2.fromScale(0.5, 0.05),
		UDim2.fromScale(0.96, textHeight)
	)
	label.Text = text
	if subtitle then
		UIElements.createLabel(
			gui,
			"Subtitle",
			UDim2.fromScale(0.5, 0.62),
			UDim2.fromScale(0.96, 0.32)
		).Text =
			subtitle
	end
	return gui
end

return UIElements
