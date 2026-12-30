--!strict
-- Il pannello dell'auto in uso, con due pagine: i potenziamenti, una riga per statistica con livelli e
-- prezzo, e le vernici (PaintPicker). Si chiude da solo quando ci si allontana dall'auto o si apre un altro
-- pannello. Le richieste al server le manda GarageController.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PaintPicker = require(script.Parent.PaintPicker)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)

local COLORS = UIElements.COLORS

local ROWS_TOP = 0.24
local ROW_HEIGHT = 0.205
local CLOSE_STUDS = 32
local DISTANCE_CHECK_SECONDS = 0.3

type Row = {
	statId: string,
	label: TextLabel,
	levels: { Frame },
	button: TextButton,
}

local panel: Frame
local upgradesView: Frame
local paintPicker: PaintPicker.Picker
local pageButton: TextButton
local titleLabel: TextLabel
local potentialLabel: TextLabel
local rows: { Row } = {}
local shownCar: Types.CarData? = nil
local buyHandler: ((statId: string) -> ())? = nil
local paintHandler: ((paintId: string) -> ())? = nil
-- Quante volte è stato aperto: ferma il controllo della distanza dell'apertura precedente.
local openCount = 0

local UpgradeController = {}

local function createRow(index: number, statId: string): Row
	local top = ROWS_TOP + (index - 1) * ROW_HEIGHT
	local label = UIElements.createLabel(
		upgradesView,
		statId,
		UDim2.fromScale(0.34, top),
		UDim2.fromScale(0.6, 0.1),
		"Note"
	)
	label.TextXAlignment = Enum.TextXAlignment.Left
	local levels = {}
	for level = 1, UpgradeConfig.MAX_LEVEL do
		local bar = Instance.new("Frame")
		bar.Name = `Level{level}`
		bar.Position = UDim2.fromScale(0.04 + (level - 1) * 0.15, top + 0.12)
		bar.Size = UDim2.fromScale(0.13, 0.045)
		bar.BorderSizePixel = 0
		bar.Parent = upgradesView
		UIElements.addCorner(bar, 0.5)
		UIElements.addBorder(bar, COLORS.Line)
		levels[level] = bar
	end
	local button = UIElements.createButton(
		upgradesView,
		`Buy{statId}`,
		UDim2.fromScale(0.82, top + 0.01),
		UDim2.fromScale(0.29, 0.15),
		COLORS.Go,
		"",
		"Fill",
		"Note"
	)
	button.Activated:Connect(function()
		if buyHandler then
			buyHandler(statId)
		end
	end)
	return { statId = statId, label = label, levels = levels, button = button }
end

local function close()
	panel.Visible = false
end

-- Vale anche quando a chiuderlo è un altro pannello.
local function onVisibleChanged()
	if not panel.Visible then
		shownCar = nil
		buyHandler = nil
		paintHandler = nil
		GuiService.SelectedObject = nil
	end
end

local function isNear(position: Vector3): boolean
	local character = Players.LocalPlayer.Character
	return character ~= nil and (character:GetPivot().Position - position).Magnitude < CLOSE_STUDS
end

-- Le due pagine occupano lo stesso posto: il pulsante sotto il pannello porta all'altra.
local function showPage(isPaintPage: boolean)
	upgradesView.Visible = not isPaintPage
	paintPicker.frame.Visible = isPaintPage
	pageButton.Text = if isPaintPage then Texts.UPGRADES else Texts.PAINTS
	-- Con il controller un pulsante si preme solo se è selezionato.
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then
		GuiService.SelectedObject = if isPaintPage then paintPicker.firstButton else rows[1].button
	end
end

-- Aggiorna livelli, prezzi e vernici, se il pannello è aperto. Se intanto si è scelta un'altra auto lo
-- chiude: la vernice andrebbe su quella.
function UpgradeController.refresh(data: Types.PlayerData)
	local car = shownCar
	if not car then
		return
	elseif PlayerData.getSelectedCar(data) ~= car then
		close()
		return
	end
	paintPicker.refresh(car, data)
	local upgrades = PlayerData.getUpgrades(data, car.id)
	local upgradedCar = UpgradeConfig.getUpgradedCar(car, upgrades)
	titleLabel.Text = Texts.getCarName(car.id)
	potentialLabel.Text = Texts.formatPotential(upgradedCar.potential)
	for _, row in rows do
		local level = UpgradeConfig.getLevel(upgrades, row.statId)
		local canUpgrade = level < UpgradeConfig.MAX_LEVEL
		local price = UpgradeConfig.getPrice(car, level + 1)
		row.label.Text = Texts.formatStatChange(
			row.statId,
			UpgradeConfig.getStat(car, row.statId, level),
			if canUpgrade then UpgradeConfig.getStat(car, row.statId, level + 1) else nil
		)
		for index, bar in row.levels do
			bar.BackgroundColor3 = if index <= level then COLORS.Coins else COLORS.Row
		end
		row.button.Text = if canUpgrade then Texts.formatCoins(price) else Texts.MAX_LEVEL
		row.button.BackgroundColor3 = if canUpgrade and data.coins >= price
			then COLORS.Go
			else COLORS.Disabled
	end
end

-- position è quella dell'auto: allontanandosi il pannello si chiude, anche quando parte una corsa.
function UpgradeController.open(
	car: Types.CarData,
	data: Types.PlayerData,
	position: Vector3,
	onBuy: (statId: string) -> (),
	onPaint: (paintId: string) -> ()
)
	panel.Visible = true
	shownCar = car
	buyHandler = onBuy
	paintHandler = onPaint
	UpgradeController.refresh(data)
	showPage(false)
	openCount += 1
	local openNumber = openCount
	task.spawn(function()
		while openNumber == openCount and shownCar do
			if not isNear(position) then
				close()
			end
			task.wait(DISTANCE_CHECK_SECONDS)
		end
	end)
end

function UpgradeController.start()
	local lobbyView = UIController.getLobbyView()
	panel, titleLabel = UIElements.createSidePanel(lobbyView, "GaragePanel", 0.42, COLORS.Garage)
	panel:GetPropertyChangedSignal("Visible"):Connect(onVisibleChanged)
	UIController.addExclusivePanel(panel)
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(close)

	upgradesView = Instance.new("Frame")
	upgradesView.Name = "Upgrades"
	upgradesView.Size = UDim2.fromScale(1, 1)
	upgradesView.BackgroundTransparency = 1
	upgradesView.Parent = panel
	paintPicker = PaintPicker.create(panel, function(paintId: string)
		if paintHandler then
			paintHandler(paintId)
		end
	end)
	-- Le due pagine coprono tutto il pannello: la X deve restare sopra.
	local closeButton = panel:FindFirstChild("Close") :: TextButton
	closeButton.ZIndex = 2
	pageButton = UIElements.createButton(
		panel,
		"Page",
		UDim2.fromScale(0.5, 0.865),
		UDim2.fromScale(0.7, 0.11),
		COLORS.Album,
		Texts.PAINTS,
		"Outline",
		"Body"
	)
	pageButton.Activated:Connect(function()
		showPage(upgradesView.Visible)
	end)

	potentialLabel = UIElements.createLabel(
		upgradesView,
		"Potential",
		UDim2.fromScale(0.44, 0.13),
		UDim2.fromScale(0.78, 0.08),
		"Note"
	)
	potentialLabel.TextXAlignment = Enum.TextXAlignment.Left
	for index, statId in UpgradeConfig.STAT_IDS do
		rows[index] = createRow(index, statId)
	end
end

return UpgradeController
