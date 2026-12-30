--!strict
-- Lo stile del gioco: fondo scuro uguale per tutti, bordi spessi e tondi, un colore proprio per ogni
-- elemento. Riquadri, scritte, pulsanti e insegne nascono da qui.

local TweenService = game:GetService("TweenService")

export type TextStyle = "Title" | "Body" | "Note"
-- Fill: pieno del suo colore, per l'azione principale. Outline: scuro con il bordo colorato. Swatch:
-- pieno e senza margini, per chi ci disegna sopra.
export type ButtonLook = "Fill" | "Outline" | "Swatch"

local COLORS = {
	Base = Color3.fromRGB(27, 26, 51),
	-- Righe e caselle dentro un riquadro.
	Row = Color3.fromRGB(42, 41, 73),
	Line = Color3.fromRGB(14, 13, 31),
	Text = Color3.fromRGB(255, 255, 255),
	Muted = Color3.fromRGB(169, 175, 198),
	Disabled = Color3.fromRGB(110, 112, 135),

	Coins = Color3.fromRGB(255, 210, 60),
	Album = Color3.fromRGB(181, 123, 255),
	Map = Color3.fromRGB(47, 214, 222),
	Friends = Color3.fromRGB(255, 127, 203),
	Queue = Color3.fromRGB(77, 139, 255),
	Go = Color3.fromRGB(70, 225, 95),
	Garage = Color3.fromRGB(255, 154, 61),
	Danger = Color3.fromRGB(255, 75, 70),
}

-- Altezza massima delle scritte, in parti di schermo: così la stessa cosa è grande uguale ovunque.
local TEXT_SIZES: { [TextStyle]: number } = {
	Title = 0.06, -- provvisorio
	Body = 0.042, -- provvisorio
	Note = 0.032, -- provvisorio
}
local BORDER_THICKNESS = 0.0065 -- provvisorio
local TEXT_OUTLINE_THICKNESS = 0.0035 -- provvisorio
local CORNER_RADIUS = 0.024 -- provvisorio
-- Margine tra scritta e bordo di un pulsante, in parti del pulsante.
local BUTTON_PADDING = Vector2.new(0.07, 0.12)
-- Quanto è alta e quanto è scura la parte bassa di un pulsante, che gli dà spessore.
local LIP_START = 0.86
local LIP_TRANSPARENCY = 0.72
local PRESSED_SCALE = 0.93
local PRESS_TWEEN = TweenInfo.new(0.08)
local RELEASE_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Back)
local OPEN_SCALE = 0.85
local OPEN_TWEEN = TweenInfo.new(0.22, Enum.EasingStyle.Back)

-- Ciò che va rifatto quando cambia l'altezza dello schermo.
local resizers: { [Instance]: (screenHeight: number) -> () } = {}
local isWatchingScreen = false

local UIElements = { COLORS = COLORS }

local function getScreenHeight(): number
	local camera = workspace.CurrentCamera
	return if camera then math.max(camera.ViewportSize.Y, 200) else 720
end

local function resizeAll()
	local height = getScreenHeight()
	for _, resize in resizers do
		resize(height)
	end
end

-- Bordi, angoli e scritte si misurano in pixel: qui diventano parti di schermo.
local function addResizer(instance: Instance, resize: (screenHeight: number) -> ())
	local camera = workspace.CurrentCamera
	if not isWatchingScreen and camera then
		isWatchingScreen = true
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(resizeAll)
	end
	resizers[instance] = resize
	resize(getScreenHeight())
	instance.Destroying:Once(function()
		resizers[instance] = nil
	end)
end

-- Il bordo spesso di un riquadro.
function UIElements.addBorder(parent: GuiObject, color: Color3): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Border"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Parent = parent
	addResizer(stroke, function(screenHeight: number)
		stroke.Thickness = math.max(screenHeight * BORDER_THICKNESS, 2)
	end)
	return stroke
end

function UIElements.addCorner(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

-- Angoli tondi uguali per tutti, grandi e piccoli.
function UIElements.addRoundCorner(parent: Instance)
	local corner = Instance.new("UICorner")
	corner.Parent = parent
	addResizer(corner, function(screenHeight: number)
		corner.CornerRadius = UDim.new(0, math.round(screenHeight * CORNER_RADIUS))
	end)
end

function UIElements.addScale(parent: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = parent
	return scale
end

local function limitText(parent: GuiObject, style: TextStyle)
	local limit = Instance.new("UITextSizeConstraint")
	limit.Parent = parent
	addResizer(limit, function(screenHeight: number)
		limit.MaxTextSize = math.max(math.round(screenHeight * TEXT_SIZES[style]), 1)
	end)
end

-- La posizione è il centro in alto della scritta. Con style non supera la sua misura; senza, riempie il
-- suo spazio.
function UIElements.createLabel(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	style: TextStyle?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = COLORS.Text
	label.Text = ""
	label.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Color = COLORS.Line
	stroke.Thickness = 3
	stroke.Parent = label
	if style then
		limitText(label, style)
		addResizer(stroke, function(screenHeight: number)
			stroke.Thickness = math.max(screenHeight * TEXT_OUTLINE_THICKNESS, 1)
		end)
	end
	return label
end

-- Un riquadro scuro con il bordo del suo colore. La posizione è quella del punto anchor.
function UIElements.createPanel(
	parent: Instance,
	name: string,
	anchor: Vector2,
	position: UDim2,
	size: UDim2,
	color: Color3
): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = anchor
	panel.Position = position
	panel.Size = size
	panel.BackgroundColor3 = COLORS.Base
	panel.BorderSizePixel = 0
	panel.Parent = parent
	UIElements.addRoundCorner(panel)
	UIElements.addBorder(panel, color)
	return panel
end

-- La fascia scura in basso. I margini del pulsante la sposterebbero: qui si annullano.
local function addLip(button: TextButton, padding: Vector2)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.Size = UDim2.fromScale(1 / (1 - 2 * padding.X), 1 / (1 - 2 * padding.Y))
	lip.Position =
		UDim2.fromScale(-padding.X / (1 - 2 * padding.X), -padding.Y / (1 - 2 * padding.Y))
	lip.BackgroundColor3 = Color3.new()
	lip.BorderSizePixel = 0
	lip.Parent = button
	UIElements.addRoundCorner(lip)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(LIP_START, 1),
		NumberSequenceKeypoint.new(LIP_START + 0.01, LIP_TRANSPARENCY),
		NumberSequenceKeypoint.new(1, LIP_TRANSPARENCY),
	})
	gradient.Parent = lip
end

-- Il pulsante si schiaccia sotto il dito e torna su rimbalzando.
local function addPressMotion(button: TextButton)
	local scale = UIElements.addScale(button)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, PRESS_TWEEN, { Scale = PRESSED_SCALE }):Play()
	end)
	local function release()
		TweenService:Create(scale, RELEASE_TWEEN, { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

-- La posizione è il centro in alto del pulsante.
function UIElements.createButton(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	text: string,
	look: ButtonLook?,
	style: TextStyle?
): TextButton
	local isOutline = look == "Outline"
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0)
	button.Position = position
	button.Size = size
	button.BackgroundColor3 = if isOutline then COLORS.Base else color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = if isOutline then COLORS.Text else COLORS.Line
	button.Text = text
	button.Parent = parent
	UIElements.addRoundCorner(button)
	UIElements.addBorder(button, if isOutline then color else COLORS.Line)
	local padding = Vector2.zero
	if look ~= "Swatch" then
		padding = BUTTON_PADDING
		local margin = Instance.new("UIPadding")
		margin.PaddingLeft = UDim.new(padding.X, 0)
		margin.PaddingRight = UDim.new(padding.X, 0)
		margin.PaddingTop = UDim.new(padding.Y, 0)
		margin.PaddingBottom = UDim.new(padding.Y, 0)
		margin.Parent = button
	end
	addLip(button, padding)
	addPressMotion(button)
	if style then
		limitText(button, style)
	end
	return button
end

-- La X rossa nell'angolo in alto a destra di un riquadro.
function UIElements.createCloseButton(panel: Frame, onClose: () -> ())
	local button = UIElements.createButton(
		panel,
		"Close",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(0.09, 0.09),
		COLORS.Danger,
		"X",
		"Outline"
	)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.fromScale(0.97, 0.025)
	button.SizeConstraint = Enum.SizeConstraint.RelativeYY
	button.Activated:Connect(function()
		onClose()
	end)
end

-- I pannelli a scomparsa della lobby stanno tutti qui, accanto ai pulsanti che li aprono; width in parti di
-- schermo. Restituisce anche la scritta del titolo.
function UIElements.createSidePanel(
	parent: Instance,
	name: string,
	width: number,
	color: Color3
): (Frame, TextLabel)
	local panel = UIElements.createPanel(
		parent,
		name,
		Vector2.zero,
		UDim2.fromScale(0.13, 0.13),
		UDim2.fromScale(width, 0.73),
		color
	)
	-- Toccando il pannello non si deve cliccare ciò che c'è dietro.
	panel.Active = true
	panel.Visible = false
	local titleLabel = UIElements.createLabel(
		panel,
		"Title",
		UDim2.fromScale(0.44, 0.02),
		UDim2.fromScale(0.78, 0.1),
		"Title"
	)
	titleLabel.TextColor3 = color
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	UIElements.createCloseButton(panel, function()
		panel.Visible = false
	end)
	return panel, titleLabel
end

-- Ogni volta che il riquadro compare si gonfia dal suo angolo, invece di apparire di colpo.
function UIElements.addOpenMotion(panel: Frame)
	local scale = UIElements.addScale(panel)
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		if panel.Visible then
			scale.Scale = OPEN_SCALE
			TweenService:Create(scale, OPEN_TWEEN, { Scale = 1 }):Play()
		end
	end)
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
