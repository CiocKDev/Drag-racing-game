--!strict
-- Il pannello dell'auto in uso, con due pagine: i potenziamenti, una riga per statistica con livelli e
-- prezzo, e le vernici (PaintPicker). Si chiude da solo quando ci si allontana dall'auto. Le richieste al server le manda GarageController.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PaintPicker = require(script.Parent.PaintPicker)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)

local PANEL_COLOR = Color3.fromRGB(27, 26, 51)
local BUY_COLOR = Color3.fromRGB(40, 190, 80)
local DISABLED_COLOR = Color3.fromRGB(95, 95, 110)
local CLOSE_COLOR = Color3.fromRGB(225, 60, 70)
local PAGE_BUTTON_COLOR = Color3.fromRGB(150, 85, 225)
local LEVEL_ON_COLOR = Color3.fromRGB(255, 210, 60)
local LEVEL_OFF_COLOR = Color3.fromRGB(70, 70, 95)

local ROWS_TOP = 0.27
local ROW_HEIGHT = 0.235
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
		UDim2.fromScale(0.6, 0.1)
	)
	label.TextXAlignment = Enum.TextXAlignment.Left
	local levels = {}
	for level = 1, UpgradeConfig.MAX_LEVEL do
		local bar = Instance.new("Frame")
		bar.Name = `Level{level}`
		bar.Position = UDim2.fromScale(0.04 + (level - 1) * 0.15, top + 0.12)
		bar.Size = UDim2.fromScale(0.135, 0.05)
		bar.Parent = upgradesView
		UIElements.addCorner(bar, 0.4)
		levels[level] = bar
	end
	local button = UIElements.createButton(
		upgradesView,
		`Buy{statId}`,
		UDim2.fromScale(0.82, top + 0.01),
		UDim2.fromScale(0.3, 0.16),
		BUY_COLOR,
		""
	)
	button.Activated:Connect(function()
		if buyHandler then
			buyHandler(statId)
		end
	end)
	return { statId = statId, label = label, levels = levels, button = button }
end

local function close()
	shownCar = nil
	buyHandler = nil
	paintHandler = nil
	panel.Visible = false
	GuiService.SelectedObject = nil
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
			bar.BackgroundColor3 = if index <= level then LEVEL_ON_COLOR else LEVEL_OFF_COLOR
		end
		row.button.Text = if canUpgrade then Texts.formatCoins(price) else Texts.MAX_LEVEL
		row.button.BackgroundColor3 = if canUpgrade and data.coins >= price
			then BUY_COLOR
			else DISABLED_COLOR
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
	shownCar = car
	buyHandler = onBuy
	paintHandler = onPaint
	UpgradeController.refresh(data)
	panel.Visible = true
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

function UpgradeController.init()
	local screen = Instance.new("ScreenGui")
	screen.Name = "UpgradeGui"
	screen.ResetOnSpawn = false

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.fromScale(0.98, 0.56)
	panel.Size = UDim2.fromScale(0.42, 0.6)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	panel.Parent = screen
	UIElements.addCorner(panel, 0.06)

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
	pageButton = UIElements.createButton(
		panel,
		"Page",
		UDim2.fromScale(0.5, 1.02),
		UDim2.fromScale(0.6, 0.13),
		PAGE_BUTTON_COLOR,
		Texts.PAINTS
	)
	pageButton.Activated:Connect(function()
		showPage(upgradesView.Visible)
	end)

	titleLabel = UIElements.createLabel(
		panel,
		"Title",
		UDim2.fromScale(0.45, 0.02),
		UDim2.fromScale(0.7, 0.13)
	)
	potentialLabel = UIElements.createLabel(
		upgradesView,
		"Potential",
		UDim2.fromScale(0.45, 0.15),
		UDim2.fromScale(0.7, 0.08)
	)
	local closeButton = UIElements.createButton(
		panel,
		"Close",
		UDim2.fromScale(0.92, 0.03),
		UDim2.fromScale(0.1, 0.13),
		CLOSE_COLOR,
		"X"
	)
	closeButton.Activated:Connect(close)
	for index, statId in UpgradeConfig.STAT_IDS do
		rows[index] = createRow(index, statId)
	end
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return UpgradeController
