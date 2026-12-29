--!strict
-- La mappa: una casella per zona. Quelle mai viste sono in ombra con "?"; quelle viste solo grazie a un
-- evento raro mostrano il premio ancora da conquistare. Si apre dal pulsante della lobby.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local RewardConfig = require(ReplicatedStorage.Shared.RewardConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local PANEL_COLOR = Color3.fromRGB(27, 26, 51)
local CLOSE_COLOR = Color3.fromRGB(225, 60, 70)
local HIDDEN_COLOR = Color3.fromRGB(45, 44, 70)
local HIDDEN_TEXT_COLOR = Color3.fromRGB(120, 120, 145)
local TEXT_COLOR = Color3.fromRGB(255, 255, 255)
local REWARD_COLOR = Color3.fromRGB(255, 210, 60)
-- Quanto si scurisce una zona vista ma non ancora conquistata.
local SEEN_DARKNESS = 0.55
local COLUMN_COUNT = 4
local GRID_TOP = 0.16
local GRID_HEIGHT = 0.81

type Tile = {
	frame: Frame,
	nameLabel: TextLabel,
	startLabel: TextLabel,
	stateLabel: TextLabel,
	hiddenLabel: TextLabel,
}

local panel: Frame
local titleLabel: TextLabel
local closeButton: TextButton
local tiles: { Tile } = {}

local MapController = {}

local function showTile(index: number, state: Types.ZoneState)
	local tile = tiles[index]
	local zone = ZoneConfig.ZONES[index]
	local zoneStart = ZoneConfig.getZoneStart(index)
	local color = Color3.fromHex(zone.colorHex)
	local isHidden = state == "Hidden"
	tile.hiddenLabel.Visible = isHidden
	tile.nameLabel.Visible = not isHidden
	tile.startLabel.Visible = not isHidden
	tile.stateLabel.Visible = not isHidden
	tile.nameLabel.Text = Texts.ZONE_NAMES[zone.id]
	tile.startLabel.Text = Texts.formatZoneStart(zoneStart)
	if state == "Discovered" then
		tile.frame.BackgroundColor3 = color
		tile.stateLabel.Text = Texts.ZONE_DISCOVERED
		tile.stateLabel.TextColor3 = TEXT_COLOR
	else
		tile.frame.BackgroundColor3 = if isHidden
			then HIDDEN_COLOR
			else color:Lerp(PANEL_COLOR, SEEN_DARKNESS)
		tile.stateLabel.Text = Texts.formatZoneReward(RewardConfig.getZoneCoins(zoneStart))
		tile.stateLabel.TextColor3 = REWARD_COLOR
	end
end

local function refresh(data: Types.PlayerData)
	local discoveredCount = 0
	for index in ZoneConfig.ZONES do
		local state = PlayerData.getZoneState(data, index)
		if state == "Discovered" then
			discoveredCount += 1
		end
		showTile(index, state)
	end
	titleLabel.Text = Texts.formatMapTitle(discoveredCount, #ZoneConfig.ZONES)
end

local function close()
	if panel.Visible then
		panel.Visible = false
		GuiService.SelectedObject = nil
	end
end

local function toggle()
	if panel.Visible then
		close()
		return
	end
	panel.Visible = true
	-- Con il controller un pulsante si preme solo se è selezionato.
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then
		GuiService.SelectedObject = closeButton
	end
end

local function createTile(index: number, rowCount: number): Tile
	local column = (index - 1) % COLUMN_COUNT
	local row = (index - 1) // COLUMN_COUNT
	local frame = Instance.new("Frame")
	frame.Name = `Zone{index}`
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position =
		UDim2.fromScale((column + 0.5) / COLUMN_COUNT, GRID_TOP + row * GRID_HEIGHT / rowCount)
	frame.Size = UDim2.fromScale(0.92 / COLUMN_COUNT, 0.9 * GRID_HEIGHT / rowCount)
	frame.Parent = panel
	UIElements.addCorner(frame, 0.12)

	local hiddenLabel = UIElements.createLabel(
		frame,
		"Hidden",
		UDim2.fromScale(0.5, 0.15),
		UDim2.fromScale(0.9, 0.7)
	)
	hiddenLabel.Text = Texts.ZONE_HIDDEN
	hiddenLabel.TextColor3 = HIDDEN_TEXT_COLOR
	return {
		frame = frame,
		nameLabel = UIElements.createLabel(
			frame,
			"ZoneName",
			UDim2.fromScale(0.5, 0.08),
			UDim2.fromScale(0.9, 0.42)
		),
		startLabel = UIElements.createLabel(
			frame,
			"Start",
			UDim2.fromScale(0.5, 0.52),
			UDim2.fromScale(0.9, 0.18)
		),
		stateLabel = UIElements.createLabel(
			frame,
			"State",
			UDim2.fromScale(0.5, 0.73),
			UDim2.fromScale(0.9, 0.2)
		),
		hiddenLabel = hiddenLabel,
	}
end

local function createPanel(parent: Frame)
	panel = Instance.new("Frame")
	panel.Name = "MapPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.55, 0.53)
	panel.Size = UDim2.fromScale(0.72, 0.8)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.05
	-- Toccando il pannello non si deve cliccare ciò che c'è dietro.
	panel.Active = true
	panel.Visible = false
	panel.Parent = parent
	UIElements.addCorner(panel, 0.05)

	titleLabel = UIElements.createLabel(
		panel,
		"Title",
		UDim2.fromScale(0.5, 0.025),
		UDim2.fromScale(0.7, 0.1)
	)
	closeButton = UIElements.createButton(
		panel,
		"Close",
		UDim2.fromScale(0.94, 0.02),
		UDim2.fromScale(0.07, 0.1),
		CLOSE_COLOR,
		"X"
	)
	closeButton.Activated:Connect(close)

	local rowCount = math.ceil(#ZoneConfig.ZONES / COLUMN_COUNT)
	for index in ZoneConfig.ZONES do
		tiles[index] = createTile(index, rowCount)
	end
end

function MapController.start()
	local lobbyView = UIController.getLobbyView()
	createPanel(lobbyView)
	UIController.addExclusivePanel(panel)
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(close)
	-- Finché non arrivano i dati si vede la mappa di chi non ha ancora corso.
	refresh(PlayerData.new())
	UIController.addDataHandler(refresh)
	UIController.setMapHandler(toggle)
end

return MapController
