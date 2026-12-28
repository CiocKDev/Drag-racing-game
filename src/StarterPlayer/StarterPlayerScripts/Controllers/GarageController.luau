--!strict
-- Il garage della lobby: ogni auto sta su una pedana. Ci si avvicina e si clicca per sceglierla; quelle
-- da comprare sono sagome scure con il prezzo. Ognuno vede le sue. Prezzo e possesso li controlla il
-- server (ShopService).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

local Remotes = ReplicatedStorage.Remotes

local LOCKED_COLOR = Color3.fromRGB(38, 38, 50)
local IN_USE_COLOR = Color3.fromRGB(40, 230, 80)
local COINS_COLOR = Color3.fromRGB(255, 210, 60)
-- Un colore per fascia, da CarData.tier.
local TIER_COLORS: { Color3 } = {
	Color3.fromRGB(80, 90, 120),
	Color3.fromRGB(40, 110, 170),
	Color3.fromRGB(130, 60, 170),
	Color3.fromRGB(190, 120, 20),
}

-- Due file, una di fronte all'altra: distanza di ognuna dal centro del garage.
local ROW_OFFSET = 34
local STAND_SIZE = Vector3.new(12, 0.6, 22)
local HITBOX_SIZE = Vector3.new(8, 7, 19)
local LABEL_SIZE = UDim2.fromScale(16, 9)
local LABEL_HEIGHT = 11
local LABEL_VISIBLE_STUDS = 150
local PROMPT_STUDS = 13
local CLICK_STUDS = 30
-- Comprare chiede di tenere premuto: non si spendono monete per sbaglio.
local BUY_HOLD_SECONDS = 0.6

type Stand = {
	car: Types.CarData,
	platform: Part,
	stateLabel: TextLabel,
	prompt: ProximityPrompt,
	clickDetector: ClickDetector,
	model: Model?,
	-- Com'è disegnata l'auto; nil finché non lo è.
	isShownOwned: boolean?,
}

local stands: { Stand } = {}
local playerData: Types.PlayerData? = nil
-- true mentre si aspetta la risposta del server.
local isWaiting = false

local GarageController = {}

local function createPart(parent: Instance, name: string, size: Vector3, position: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = position
	part.Parent = parent
	return part
end

-- Compra l'auto, o la sceglie se è già del giocatore.
local function requestCar(car: Types.CarData)
	local data = playerData
	if isWaiting or not data then
		return
	end
	local isOwned = PlayerData.ownsCar(data, car.id)
	if not isOwned and data.coins < car.price then
		UIController.showLobbyMessage(Texts.formatMissingCoins(car.price - data.coins))
		return
	end
	isWaiting = true
	local remote = if isOwned then Remotes.SelectCar else Remotes.BuyCar
	-- Se il server non risponde il garage deve restare utilizzabile.
	local hasAnswer, answer = pcall(remote.InvokeServer, remote, car.id)
	isWaiting = false
	if not hasAnswer then
		warn(`Richiesta del garage per {car.id} non riuscita: {answer}`)
		answer = "Unavailable"
	end
	UIController.showLobbyMessage(
		if answer == "Done"
			then Texts.formatCarChosen(car.id)
			else Texts.SHOP_MESSAGES[answer] or Texts.SHOP_MESSAGES.Unavailable
	)
end

local function drawCar(stand: Stand, isOwned: boolean)
	if stand.isShownOwned == isOwned then
		return
	end
	stand.isShownOwned = isOwned
	if stand.model then
		stand.model:Destroy()
	end
	local model = CarRenderer.build(stand.car)
	if not isOwned then
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Color = LOCKED_COLOR
			end
		end
	end
	model:PivotTo(stand.platform.CFrame + Vector3.new(0, STAND_SIZE.Y / 2, 0))
	model.Parent = stand.platform
	stand.model = model
end

local function refresh(data: Types.PlayerData)
	local selectedCar = PlayerData.getSelectedCar(data)
	for _, stand in stands do
		local car = stand.car
		local isOwned = PlayerData.ownsCar(data, car.id)
		local isSelected = car == selectedCar
		drawCar(stand, isOwned)
		stand.platform.Color = if isSelected then IN_USE_COLOR else TIER_COLORS[car.tier]
		stand.platform.Material = if isSelected
			then Enum.Material.Neon
			else Enum.Material.SmoothPlastic
		stand.stateLabel.Text = if isSelected
			then Texts.CAR_IN_USE
			elseif isOwned then Texts.CAR_OWNED
			else Texts.formatCoins(car.price)
		stand.prompt.Enabled = not isSelected
		stand.prompt.ActionText = if isOwned then Texts.SELECT else Texts.BUY
		stand.prompt.HoldDuration = if isOwned then 0 else BUY_HOLD_SECONDS
		-- Il click diretto sull'auto sceglie soltanto: a 0 il cursore non cambia.
		stand.clickDetector.MaxActivationDistance = if isOwned and not isSelected
			then CLICK_STUDS
			else 0
	end
end

-- Gli eventi che non hanno tutte le auto.
local function getSpecialEventIds(car: Types.CarData): { string }
	local eventIds = {}
	for _, event in LuckConfig.getEvents(car) do
		if event.minCarTier > 1 and event.minCarTier <= car.tier then
			table.insert(eventIds, event.id)
		end
	end
	return eventIds
end

local function createStand(parent: Instance, car: Types.CarData, position: CFrame): Stand
	local platform = createPart(parent, car.id, STAND_SIZE, position)
	-- Le auto non hanno collisioni: questa scatola invisibile si può cliccare e non si attraversa.
	local hitbox = createPart(
		platform,
		"Hitbox",
		HITBOX_SIZE,
		position + Vector3.new(0, (STAND_SIZE.Y + HITBOX_SIZE.Y) / 2, 0)
	)
	hitbox.Transparency = 1

	local clickDetector = Instance.new("ClickDetector")
	clickDetector.Parent = hitbox
	clickDetector.MouseClick:Connect(function()
		requestCar(car)
	end)

	-- Davanti al muso, dove arriva chi si avvicina.
	local front = Instance.new("Attachment")
	front.Position = Vector3.new(0, 0, -HITBOX_SIZE.Z / 2)
	front.Parent = hitbox
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = Texts.getCarName(car.id)
	prompt.MaxActivationDistance = PROMPT_STUDS
	prompt.RequiresLineOfSight = false
	prompt.Parent = front
	prompt.Triggered:Connect(function()
		requestCar(car)
	end)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = LABEL_SIZE
	billboard.StudsOffsetWorldSpace = Vector3.new(0, LABEL_HEIGHT, 0)
	billboard.MaxDistance = LABEL_VISIBLE_STUDS
	billboard.LightInfluence = 0
	billboard.Parent = platform
	local function createLine(name: string, top: number, height: number): TextLabel
		return UIElements.createLabel(
			billboard,
			name,
			UDim2.fromScale(0.5, top),
			UDim2.fromScale(1, height)
		)
	end
	createLine("CarName", 0, 0.3).Text = Texts.getCarName(car.id)
	local stateLabel = createLine("State", 0.3, 0.24)
	stateLabel.TextColor3 = COINS_COLOR
	createLine("BaseSpeed", 0.55, 0.15).Text = Texts.formatBaseSpeed(car.baseSpeedKmh)
	createLine("Potential", 0.7, 0.15).Text = Texts.formatPotential(car.potential)
	createLine("Events", 0.85, 0.15).Text = Texts.formatSpecialEvents(getSpecialEventIds(car))
	return {
		car = car,
		platform = platform,
		stateLabel = stateLabel,
		prompt = prompt,
		clickDetector = clickDetector,
		model = nil,
		isShownOwned = nil,
	}
end

function GarageController.start()
	local floor =
		workspace:WaitForChild("Lobby"):WaitForChild("Garage"):WaitForChild("Floor") :: BasePart
	local folder = Instance.new("Folder")
	folder.Name = "GarageCars"
	-- Le pedane si dividono la lunghezza del pavimento: un'auto in più trova posto da sola.
	local carsPerRow = math.ceil(#CarConfig.CAR_LIST / 2)
	local spacing = floor.Size.X / carsPerRow
	for index, car in CarConfig.CAR_LIST do
		local column = (index - 1) // 2
		local side = if index % 2 == 1 then -1 else 1
		local x = (column + 0.5) * spacing - floor.Size.X / 2
		local y = (floor.Size.Y + STAND_SIZE.Y) / 2
		-- Il davanti di un'auto è verso -Z: la fila a Z negativo si gira verso il centro.
		local turn = CFrame.Angles(0, if side < 0 then math.pi else 0, 0)
		local position = floor.CFrame * CFrame.new(x, y, side * ROW_OFFSET) * turn
		table.insert(stands, createStand(folder, car, position))
	end
	folder.Parent = workspace
	UIController.setDataHandler(function(data: Types.PlayerData)
		playerData = data
		refresh(data)
	end)
end

return GarageController
