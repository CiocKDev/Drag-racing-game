--!strict
-- I container della lobby: ci si avvicina a uno e si apre il pannello con le auto che può contenere, la
-- percentuale di ognuna e quelle che si hanno già. Si compra tenendo premuto. Prezzo ed estrazione li
-- decide il server (ContainerService).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local ContainerConfig = require(ReplicatedStorage.Shared.ContainerConfig)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

local COLORS = UIElements.COLORS

-- Larghezza, altezza e lunghezza di un container; le porte sono sul davanti, verso -Z.
local BOX_SIZE = Vector3.new(10, 9, 18)
local EDGE_STUDS = 0.5
local LABEL_SIZE = UDim2.fromScale(11, 4)
local LABEL_HEIGHT = 8
local LABEL_VISIBLE_STUDS = 150
local PROMPT_STUDS = 13
local CLOSE_STUDS = 24
local DISTANCE_CHECK_SECONDS = 0.3

-- Le righe delle auto si dividono questo spazio, in parti di pannello.
local ROWS_TOP = 0.14
local ROWS_HEIGHT = 0.54
local MAX_ROW_HEIGHT = 0.135
local ROW_FILL = 0.88

local panel: Frame
local titleLabel: TextLabel
local rowsView: Frame
local buyButton: TextButton
local holdFill: Frame
local playerData: Types.PlayerData? = nil
local shownContainer: Types.ContainerData? = nil
-- Quante volte il pannello è stato aperto: ferma il controllo della distanza dell'apertura precedente.
local openCount = 0
-- Cambia a ogni pressione e a ogni rilascio: ferma l'acquisto della pressione precedente.
local holdNumber = 0
local holdTween: Tween? = nil
-- true mentre si aspetta la risposta del server.
local isWaiting = false

local ContainerController = {}

local function setHoldFill(size: number, seconds: number)
	if holdTween then
		holdTween:Cancel()
	end
	local tween = TweenService:Create(
		holdFill,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(size, 1) }
	)
	holdTween = tween
	tween:Play()
end

local function createRow(index: number, count: number, item: Types.ContainerItem, isOwned: boolean)
	local height = math.min(ROWS_HEIGHT / count, MAX_ROW_HEIGHT)
	local row = Instance.new("Frame")
	row.Name = item.carId
	row.Position = UDim2.fromScale(0.04, ROWS_TOP + (index - 1) * height)
	row.Size = UDim2.fromScale(0.92, height * ROW_FILL)
	row.BackgroundColor3 = COLORS.Row
	row.BorderSizePixel = 0
	row.Parent = rowsView
	UIElements.addRoundCorner(row)

	local nameLabel = UIElements.createLabel(
		row,
		"CarName",
		UDim2.fromScale(0.38, 0.06),
		UDim2.fromScale(0.7, 0.5),
		"Body"
	)
	nameLabel.Text = Texts.getCarName(item.carId)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	local noteLabel = UIElements.createLabel(
		row,
		"Note",
		UDim2.fromScale(0.38, 0.56),
		UDim2.fromScale(0.7, 0.38),
		"Note"
	)
	noteLabel.Text = if isOwned
		then Texts.formatOwnedInContainer(ContainerConfig.getDuplicateCoins(item.carId))
		else Texts.TIER_NAMES[CarConfig.CARS[item.carId].tier]
	noteLabel.TextColor3 = if isOwned then COLORS.Coins else COLORS.Muted
	noteLabel.TextXAlignment = Enum.TextXAlignment.Left
	local percentLabel = UIElements.createLabel(
		row,
		"Percent",
		UDim2.fromScale(0.86, 0.15),
		UDim2.fromScale(0.22, 0.7),
		"Title"
	)
	percentLabel.Text = Texts.formatPercent(item.percent)
end

-- Ridisegna il pannello, se è aperto.
local function refresh()
	local container, data = shownContainer, playerData
	if not container or not data then
		return
	end
	titleLabel.Text = Texts.getContainerName(container.id)
	rowsView:ClearAllChildren()
	for index, item in container.items do
		createRow(index, #container.items, item, PlayerData.ownsCar(data, item.carId))
	end
	buyButton.Text = Texts.formatHoldToBuy(container.price)
	buyButton.BackgroundColor3 = if data.coins >= container.price
		then COLORS.Go
		else COLORS.Disabled
end

local function requestOpening(container: Types.ContainerData)
	isWaiting = true
	-- Se il server non risponde il pannello deve restare utilizzabile.
	local remote = ReplicatedStorage.Remotes.OpenContainer
	local hasAnswer, answer = pcall(remote.InvokeServer, remote, container.id)
	isWaiting = false
	if not hasAnswer then
		warn(`OpenContainer per {container.id} non riuscita: {answer}`)
		UIController.showLobbyMessage(Texts.SHOP_MESSAGES.Unavailable)
		return
	end
	local opening = answer :: Types.ContainerResult
	UIController.showLobbyMessage(
		if opening.result == "Done" and opening.carId
			then Texts.formatContainerCar(opening.carId, opening.duplicateCoins or 0)
			else Texts.SHOP_MESSAGES[opening.result] or Texts.SHOP_MESSAGES.Unavailable
	)
end

local function releaseHold()
	holdNumber += 1
	setHoldFill(0, 0.15)
end

local function beginHold()
	local container, data = shownContainer, playerData
	if isWaiting or not container or not data then
		return
	end
	if data.coins < container.price then
		UIController.showLobbyMessage(Texts.formatMissingCoins(container.price - data.coins))
		return
	end
	holdNumber += 1
	local currentHold = holdNumber
	setHoldFill(1, ContainerConfig.HOLD_SECONDS)
	task.delay(ContainerConfig.HOLD_SECONDS, function()
		if currentHold == holdNumber and shownContainer == container and not isWaiting then
			releaseHold()
			requestOpening(container)
		end
	end)
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA
end

local function close()
	panel.Visible = false
end

-- Vale anche quando a chiuderlo è un altro pannello.
local function onVisibleChanged()
	if not panel.Visible then
		shownContainer = nil
		releaseHold()
	end
end

local function isNear(position: Vector3): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and (character:GetPivot().Position - position).Magnitude < CLOSE_STUDS
end

-- position è quella delle porte: allontanandosi il pannello si chiude.
local function open(container: Types.ContainerData, position: Vector3)
	if not playerData then
		return
	end
	releaseHold()
	panel.Visible = true
	shownContainer = container
	refresh()
	-- Con il controller un pulsante si preme solo se è selezionato.
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then
		GuiService.SelectedObject = buyButton
	end
	openCount += 1
	local openNumber = openCount
	task.spawn(function()
		while openNumber == openCount and shownContainer do
			if not isNear(position) then
				close()
			end
			task.wait(DISTANCE_CHECK_SECONDS)
		end
	end)
end

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: CFrame,
	color: Color3
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = position
	part.Parent = parent
	return part
end

-- Per ora un container è fatto di blocchi, come le auto senza modello. position è il centro della base.
local function createBox(parent: Instance, container: Types.ContainerData, position: CFrame)
	local color = Color3.fromHex(container.colorHex)
	local accent = Color3.fromHex(container.accentHex)
	local body = createPart(
		parent,
		container.id,
		BOX_SIZE,
		position * CFrame.new(0, BOX_SIZE.Y / 2, 0),
		color
	)
	local front = -BOX_SIZE.Z / 2
	for _, side in { -1, 1 } do
		local edge = createPart(
			body,
			"Edge",
			Vector3.new(EDGE_STUDS, BOX_SIZE.Y, EDGE_STUDS),
			body.CFrame * CFrame.new(side * (BOX_SIZE.X - EDGE_STUDS) / 2, 0, front),
			accent
		)
		edge.Material = Enum.Material.Neon
		createPart(
			body,
			"Door",
			Vector3.new(BOX_SIZE.X / 2 - 1, BOX_SIZE.Y - 1.5, 0.4),
			body.CFrame * CFrame.new(side * BOX_SIZE.X * 0.22, 0, front),
			color:Lerp(Color3.new(), 0.25)
		)
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Size = LABEL_SIZE
	billboard.StudsOffsetWorldSpace = Vector3.new(0, LABEL_HEIGHT, 0)
	billboard.MaxDistance = LABEL_VISIBLE_STUDS
	billboard.LightInfluence = 0
	billboard.Parent = body
	local nameLabel = UIElements.createLabel(
		billboard,
		"ContainerName",
		UDim2.fromScale(0.5, 0.04),
		UDim2.fromScale(1, 0.5)
	)
	nameLabel.Text = Texts.getContainerName(container.id)
	local priceLabel = UIElements.createLabel(
		billboard,
		"Price",
		UDim2.fromScale(0.5, 0.56),
		UDim2.fromScale(1, 0.38)
	)
	priceLabel.Text = Texts.formatCoins(container.price)
	priceLabel.TextColor3 = COLORS.Coins

	local doors = Instance.new("Attachment")
	doors.Position = Vector3.new(0, 0, front - 1)
	doors.Parent = body
	local prompt = Instance.new("ProximityPrompt")
	-- Lo disegna PromptView.
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = Texts.LOOK_INSIDE
	prompt.ObjectText = Texts.getContainerName(container.id)
	prompt.MaxActivationDistance = PROMPT_STUDS
	prompt.RequiresLineOfSight = false
	prompt.Parent = doors
	prompt.Triggered:Connect(function()
		open(container, doors.WorldPosition)
	end)
end

local function createPanel()
	local lobbyView = UIController.getLobbyView()
	panel, titleLabel = UIElements.createSidePanel(lobbyView, "ContainerPanel", 0.42, COLORS.Coins)
	panel:GetPropertyChangedSignal("Visible"):Connect(onVisibleChanged)
	UIController.addExclusivePanel(panel)
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(close)

	rowsView = Instance.new("Frame")
	rowsView.Name = "Cars"
	rowsView.Size = UDim2.fromScale(1, 1)
	rowsView.BackgroundTransparency = 1
	rowsView.Parent = panel
	-- Le righe coprono tutto il pannello: la X deve restare sopra.
	local closeButton = panel:FindFirstChild("Close") :: TextButton
	closeButton.ZIndex = 2

	local hint = UIElements.createLabel(
		panel,
		"Hint",
		UDim2.fromScale(0.5, 0.695),
		UDim2.fromScale(0.92, 0.06),
		"Note"
	)
	hint.Text = Texts.CONTAINER_HINT
	hint.TextColor3 = COLORS.Muted

	local holdBar = Instance.new("Frame")
	holdBar.Name = "HoldBar"
	holdBar.AnchorPoint = Vector2.new(0.5, 0)
	holdBar.Position = UDim2.fromScale(0.5, 0.945)
	holdBar.Size = UDim2.fromScale(0.8, 0.025)
	holdBar.BackgroundColor3 = COLORS.Row
	holdBar.BorderSizePixel = 0
	holdBar.Parent = panel
	UIElements.addCorner(holdBar, 0.5)
	holdFill = Instance.new("Frame")
	holdFill.Name = "Fill"
	holdFill.Size = UDim2.fromScale(0, 1)
	holdFill.BackgroundColor3 = COLORS.Coins
	holdFill.BorderSizePixel = 0
	holdFill.Parent = holdBar
	UIElements.addCorner(holdFill, 0.5)

	buyButton = UIElements.createButton(
		panel,
		"Buy",
		UDim2.fromScale(0.5, 0.775),
		UDim2.fromScale(0.8, 0.14),
		COLORS.Go,
		"",
		"Fill",
		"Body"
	)
	buyButton.InputBegan:Connect(function(input: InputObject)
		if isPress(input) then
			beginHold()
		end
	end)
	buyButton.MouseLeave:Connect(releaseHold)
	-- Il dito può staccarsi anche fuori dal pulsante.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if panel.Visible and isPress(input) then
			releaseHold()
		end
	end)
end

function ContainerController.start()
	createPanel()
	local place = workspace:WaitForChild("Lobby"):WaitForChild("Containers")
	local floor = place:WaitForChild("Floor") :: BasePart
	UIElements.createSign(
		place:WaitForChild("Board") :: BasePart,
		Enum.NormalId.Right,
		Texts.CONTAINERS
	)
	local folder = Instance.new("Folder")
	folder.Name = "Containers"
	-- I container si dividono la lunghezza del pavimento, con le porte verso il centro del piazzale.
	local spacing = floor.Size.Z / #ContainerConfig.CONTAINER_LIST
	for index, container in ContainerConfig.CONTAINER_LIST do
		local z = (index - 0.5) * spacing - floor.Size.Z / 2
		local position = floor.CFrame
			* CFrame.new(-2, floor.Size.Y / 2, z)
			* CFrame.Angles(0, -math.pi / 2, 0)
		createBox(folder, container, position)
	end
	folder.Parent = workspace
	UIController.addDataHandler(function(data: Types.PlayerData)
		playerData = data
		refresh()
	end)
end

return ContainerController
