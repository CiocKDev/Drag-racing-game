--!strict
-- Il garage: tutte le auto, l'anteprima che gira, le statistiche, COMPRA e SCEGLI. Chiede e basta:
-- prezzo e possesso li controlla il server (ShopService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

local Remotes = ReplicatedStorage.Remotes

local BACKGROUND_COLOR = Color3.fromRGB(24, 22, 48)
local BUY_COLOR = Color3.fromRGB(40, 190, 80)
local SELECT_COLOR = Color3.fromRGB(70, 110, 230)
local DISABLED_COLOR = Color3.fromRGB(95, 95, 110)
local BAR_COLOR = Color3.fromRGB(255, 200, 40)
local COINS_COLOR = Color3.fromRGB(255, 210, 60)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local WARNING_COLOR = Color3.fromRGB(255, 120, 110)
-- Un colore per fascia, da CarData.tier.
local TIER_COLORS: { Color3 } = {
	Color3.fromRGB(80, 90, 120),
	Color3.fromRGB(40, 110, 170),
	Color3.fromRGB(130, 60, 170),
	Color3.fromRGB(190, 120, 20),
}

local COLUMN_COUNT = 3
local CARD_GAP = 8
-- Altezza di una scheda rispetto alla larghezza.
local CARD_SHAPE = 0.72
local TURN_RADIANS_PER_SECOND = 0.7
-- Da dove si guarda un'auto, e a quante volte la sua grandezza.
local VIEW_DIRECTION = Vector3.new(-0.75, 0.5, -1).Unit
local VIEW_DISTANCE = 1.25
local VIEW_DEGREES = 40

type Card = {
	button: TextButton,
	stroke: UIStroke,
	stateLabel: TextLabel,
}

local screen: ScreenGui
local cards: { [string]: Card } = {}
local preview: ViewportFrame
local nameLabel: TextLabel
local tierLabel: TextLabel
local potentialLabel: TextLabel
local potentialBar: Frame
local eventsLabel: TextLabel
local messageLabel: TextLabel
local actionButton: TextButton

-- nil finché non arrivano i dati del giocatore.
local playerData: Types.PlayerData? = nil
local shownCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local previewModel: Model? = nil
-- Attiva solo a garage aperto.
local turnConnection: RBXScriptConnection? = nil
-- true mentre si aspetta la risposta del server.
local isWaiting = false

local GarageController = {}

local function getMaxPotential(): number
	local maxPotential = 0
	for _, car in CarConfig.CAR_LIST do
		maxPotential = math.max(maxPotential, car.potential)
	end
	return maxPotential
end

local function createViewport(parent: Instance, position: UDim2, size: UDim2): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Preview"
	viewport.AnchorPoint = Vector2.new(0.5, 0)
	viewport.Position = position
	viewport.Size = size
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(170, 170, 180)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(1, -2, 1)
	viewport.Parent = parent

	local camera = Instance.new("Camera")
	camera.FieldOfView = VIEW_DEGREES
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	return viewport
end

-- Mette l'auto nel riquadro e la inquadra tutta, anche mentre gira.
local function showInViewport(viewport: ViewportFrame, car: Types.CarData): Model
	local model = CarRenderer.build(car)
	model.Parent = viewport
	local camera = viewport.CurrentCamera
	if camera then
		local size = model:GetExtentsSize()
		local center = Vector3.new(0, size.Y / 2, 0)
		local position = center + VIEW_DIRECTION * size.Magnitude * VIEW_DISTANCE
		camera.CFrame = CFrame.lookAt(position, center)
	end
	return model
end

local function getStateText(car: Types.CarData): string
	if playerData and PlayerData.ownsCar(playerData, car.id) then
		local isSelected = PlayerData.getSelectedCar(playerData).id == car.id
		return if isSelected then Texts.CAR_IN_USE else Texts.CAR_OWNED
	end
	return Texts.formatCoins(car.price)
end

local function setAction(text: string, color: Color3, isEnabled: boolean)
	actionButton.Text = text
	actionButton.BackgroundColor3 = color
	actionButton.Active = isEnabled
	actionButton.AutoButtonColor = isEnabled
end

local function setMessage(text: string)
	messageLabel.Text = text
end

-- Ciò che dipende dai dati del giocatore: stato delle schede e pulsante.
local function refresh()
	for _, car in CarConfig.CAR_LIST do
		local card = cards[car.id]
		card.stateLabel.Text = getStateText(car)
		card.stroke.Enabled = car == shownCar
	end
	local data = playerData
	if not data then
		setAction(Texts.DATA_LOADING, DISABLED_COLOR, false)
	elseif not PlayerData.ownsCar(data, shownCar.id) then
		local missingCoins = shownCar.price - data.coins
		local text = `{Texts.BUY}  {Texts.formatCoins(shownCar.price)}`
		setAction(text, if missingCoins > 0 then DISABLED_COLOR else BUY_COLOR, missingCoins <= 0)
		setMessage(if missingCoins > 0 then Texts.formatMissingCoins(missingCoins) else "")
	elseif PlayerData.getSelectedCar(data) == shownCar then
		setAction(Texts.CAR_IN_USE, DISABLED_COLOR, false)
	else
		setAction(Texts.SELECT, SELECT_COLOR, true)
	end
end

local function getSpecialEventIds(car: Types.CarData): { string }
	local eventIds = {}
	for _, event in LuckConfig.EVENTS do
		if event.minCarTier > 1 and event.minCarTier <= car.tier then
			table.insert(eventIds, event.id)
		end
	end
	return eventIds
end

local function showCar(car: Types.CarData)
	shownCar = car
	if previewModel then
		previewModel:Destroy()
	end
	previewModel = showInViewport(preview, car)
	nameLabel.Text = Texts.getCarName(car.id)
	tierLabel.Text = Texts.TIER_NAMES[car.tier]
	potentialLabel.Text = Texts.formatPotential(car.potential)
	potentialBar.Size = UDim2.fromScale(car.potential / getMaxPotential(), 1)
	eventsLabel.Text = Texts.formatSpecialEvents(getSpecialEventIds(car))
	setMessage("")
	refresh()
end

-- Compra o sceglie l'auto mostrata.
local function onActionActivated()
	local data = playerData
	if isWaiting or not actionButton.Active or not data then
		return
	end
	local carId = shownCar.id
	local isOwned = PlayerData.ownsCar(data, carId)
	isWaiting = true
	local remote = if isOwned then Remotes.SelectCar else Remotes.BuyCar
	-- Se il server non risponde il garage deve restare utilizzabile.
	local hasAnswer, answer = pcall(remote.InvokeServer, remote, carId)
	isWaiting = false
	if not hasAnswer then
		warn(`Richiesta del garage per {carId} non riuscita: {answer}`)
		answer = "Unavailable"
	end
	-- Se è andata bene lo schermo cambia con i dati nuovi, che arrivano da soli.
	if answer ~= "Done" and shownCar.id == carId then
		setMessage(Texts.SHOP_MESSAGES[answer] or Texts.SHOP_MESSAGES.Unavailable)
	end
end

local function open()
	if playerData then
		showCar(PlayerData.getSelectedCar(playerData))
	else
		showCar(shownCar)
	end
	screen.Enabled = true
	UIController.selectForGamepad(cards[shownCar.id].button)
	local angle = 0
	turnConnection = RunService.PreRender:Connect(function(frameSeconds: number)
		angle += frameSeconds * TURN_RADIANS_PER_SECOND
		if previewModel then
			previewModel:PivotTo(CFrame.Angles(0, angle, 0))
		end
	end)
end

local function close()
	if turnConnection then
		turnConnection:Disconnect()
		turnConnection = nil
	end
	screen.Enabled = false
	UIController.setResultVisible(true)
end

local function createCard(parent: Instance, order: number, car: Types.CarData): Card
	local button = Instance.new("TextButton")
	button.Name = car.id
	button.LayoutOrder = order
	button.BackgroundColor3 = TIER_COLORS[car.tier]
	button.Text = ""
	button.Parent = parent
	UIElements.addCorner(button, 0.1)

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = TEXT_COLOR
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Enabled = false
	stroke.Parent = button

	local viewport = createViewport(button, UDim2.fromScale(0.5, 0.02), UDim2.fromScale(0.96, 0.6))
	showInViewport(viewport, car)
	local carLabel = UIElements.createLabel(
		button,
		"CarName",
		UDim2.fromScale(0.5, 0.6),
		UDim2.fromScale(0.92, 0.19)
	)
	carLabel.Text = Texts.getCarName(car.id)
	local stateLabel = UIElements.createLabel(
		button,
		"State",
		UDim2.fromScale(0.5, 0.79),
		UDim2.fromScale(0.92, 0.17)
	)
	stateLabel.TextColor3 = COINS_COLOR

	button.Activated:Connect(function()
		showCar(car)
	end)
	return { button = button, stroke = stroke, stateLabel = stateLabel }
end

local function createCardList(parent: Instance)
	local list = Instance.new("ScrollingFrame")
	list.Name = "Cars"
	list.Position = UDim2.fromScale(0.03, 0.15)
	list.Size = UDim2.fromScale(0.5, 0.82)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = parent

	-- I bordi delle schede finirebbero tagliati.
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, CARD_GAP)
	padding.PaddingLeft = UDim.new(0, CARD_GAP)
	padding.PaddingBottom = UDim.new(0, CARD_GAP)
	padding.Parent = list

	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(CARD_GAP, CARD_GAP)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list

	-- In pixel: in un elenco che scorre le misure in scala seguirebbero il contenuto.
	local function resizeCards()
		local freeWidth = list.AbsoluteSize.X - list.ScrollBarThickness - CARD_GAP
		local width = math.max(math.floor(freeWidth / COLUMN_COUNT) - CARD_GAP, 1)
		grid.CellSize = UDim2.fromOffset(width, math.floor(width * CARD_SHAPE))
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(resizeCards)
	resizeCards()

	for order, car in CarConfig.CAR_LIST do
		cards[car.id] = createCard(list, order, car)
	end
end

local function createDetails(parent: Instance)
	local details = Instance.new("Frame")
	details.Name = "Details"
	details.Position = UDim2.fromScale(0.55, 0.02)
	details.Size = UDim2.fromScale(0.43, 0.96)
	details.BackgroundTransparency = 1
	details.Parent = parent

	local function createLabel(name: string, top: number, height: number): TextLabel
		return UIElements.createLabel(
			details,
			name,
			UDim2.fromScale(0.5, top),
			UDim2.fromScale(0.96, height)
		)
	end
	nameLabel = createLabel("CarName", 0, 0.11)
	tierLabel = createLabel("Tier", 0.11, 0.05)
	preview = createViewport(details, UDim2.fromScale(0.5, 0.16), UDim2.fromScale(1, 0.42))
	potentialLabel = createLabel("Potential", 0.58, 0.06)

	local barFrame = Instance.new("Frame")
	barFrame.Name = "PotentialBar"
	barFrame.AnchorPoint = Vector2.new(0.5, 0)
	barFrame.Position = UDim2.fromScale(0.5, 0.65)
	barFrame.Size = UDim2.fromScale(0.8, 0.03)
	barFrame.BackgroundColor3 = DISABLED_COLOR
	barFrame.BorderSizePixel = 0
	barFrame.Parent = details
	potentialBar = Instance.new("Frame")
	potentialBar.Name = "Fill"
	potentialBar.BackgroundColor3 = BAR_COLOR
	potentialBar.BorderSizePixel = 0
	potentialBar.Parent = barFrame

	eventsLabel = createLabel("Events", 0.695, 0.05)
	messageLabel = createLabel("Message", 0.755, 0.05)
	messageLabel.TextColor3 = WARNING_COLOR
	actionButton = UIElements.createButton(
		details,
		"Action",
		UDim2.fromScale(0.5, 0.82),
		UDim2.fromScale(0.8, 0.15),
		DISABLED_COLOR,
		""
	)
	actionButton.Activated:Connect(onActionActivated)
end

local function onDataUpdate(data: Types.PlayerData)
	playerData = data
	setMessage("")
	refresh()
end

function GarageController.init()
	screen = Instance.new("ScreenGui")
	screen.Name = "GarageGui"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	-- Sotto l'altra interfaccia: le monete in alto a sinistra restano visibili.
	screen.DisplayOrder = -1

	local background = Instance.new("Frame")
	background.Name = "Background"
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = BACKGROUND_COLOR
	background.BorderSizePixel = 0
	background.Parent = screen

	local backButton = UIElements.createButton(
		background,
		"Back",
		UDim2.fromScale(0.44, 0.03),
		UDim2.fromScale(0.16, 0.09),
		SELECT_COLOR,
		Texts.BACK
	)
	backButton.Activated:Connect(close)
	createCardList(background)
	createDetails(background)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	UIController.setDataHandler(onDataUpdate)
	UIController.setGarageHandler(open)
end

return GarageController
