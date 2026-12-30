--!strict
-- I segnalini sopra le auto negli zoom: un nome e un punto colorato, grandi uguali a ogni distanza.

local UIElements = require(script.Parent.UIElements)

local WIDTH = 170
local LABEL_HEIGHT = 24
local DOT_SIZE = 14
-- Ogni segnalino è un po' più alto del precedente: con le auto vicine i nomi non si coprono.
local BASE_HEIGHT = 46
local STEP_HEIGHT = 26

type Tag = {
	part: Part,
	gui: BillboardGui,
	label: TextLabel,
	coloredFrames: { Frame },
}

local tags: { Tag } = {}

local RacerTags = {}

local function createTag(index: number): Tag
	local part = Instance.new("Part")
	part.Name = "RacerTag"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = workspace

	local height = BASE_HEIGHT + (index - 1) * STEP_HEIGHT
	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(WIDTH, height)
	-- Il punto colorato, in basso, sta proprio sull'auto.
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.Enabled = false
	gui.Parent = part

	local label = UIElements.createLabel(gui, "Name", UDim2.new(), UDim2.new(1, 0, 0, LABEL_HEIGHT))
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0, LABEL_HEIGHT)
	line.Size = UDim2.new(0, 3, 1, -LABEL_HEIGHT)
	line.BorderSizePixel = 0
	line.Parent = gui
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 1)
	dot.Position = UDim2.fromScale(0.5, 1)
	dot.Size = UDim2.fromOffset(DOT_SIZE, DOT_SIZE)
	dot.Parent = gui
	UIElements.addCorner(dot, 0.5)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = dot
	return { part = part, gui = gui, label = label, coloredFrames = { line, dot } }
end

-- index, da 1, è il posto del segnalino: resta lo stesso per tutto lo zoom.
function RacerTags.show(index: number, position: Vector3, text: string, color: Color3)
	while #tags < index do
		table.insert(tags, createTag(#tags + 1))
	end
	local tag = tags[index]
	tag.part.Position = position
	tag.label.Text = text
	tag.label.TextColor3 = color
	for _, frame in tag.coloredFrames do
		frame.BackgroundColor3 = color
	end
	tag.gui.Enabled = true
end

-- Spegne i segnalini dal numero firstIndex in poi.
function RacerTags.hideFrom(firstIndex: number)
	for index = firstIndex, #tags do
		tags[index].gui.Enabled = false
	end
end

return RacerTags
