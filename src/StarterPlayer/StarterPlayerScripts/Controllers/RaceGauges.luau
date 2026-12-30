--!strict
-- In basso al centro durante la corsa: la barra della carica alla partenza, poi il contagiri con la marcia.
-- Il momento esatto è sempre al centro. A ogni cambio lampo, anello, scintille e marcia che rimbalza.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local GaugeMotion = require(ReplicatedStorage.Shared.GaugeMotion)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)

local COLORS = UIElements.COLORS
local TONE_COLORS: { [GaugeMotion.Tone]: Color3 } = {
	Base = Color3.fromRGB(58, 60, 104),
	Good = COLORS.Go,
	Perfect = Color3.fromRGB(255, 225, 60),
	Limit = COLORS.Danger,
}
local QUALITY_COLORS: { [Types.ClickQuality]: Color3 } = {
	Miss = COLORS.Danger,
	Good = COLORS.Go,
	Perfect = Color3.fromRGB(255, 225, 60),
}
local IDEAL_CHARGE = RaceConfig.IDEAL_HOLD_SECONDS / RaceConfig.BURN_HOLD_SECONDS

-- Il centro in basso delle due barre, in parti di schermo.
local GAUGE_BOTTOM = 0.95
-- Da quanto in basso entra il contagiri, in parti di schermo.
local ENTRANCE_DROP = 0.2
-- Quanto trema la lancetta sul limitatore, in parti di barra.
local LIMITER_SHAKE = 0.03
-- Quanto trema tutta la barra a carica piena o sul limitatore, in parti di schermo.
local GAUGE_SHAKE = 0.004
-- Quanto si gonfia la barra a un cambio, rispetto a una scritta che rimbalza.
local GAUGE_BOUNCE_SHARE = 0.3

type Gauge = { frame: Frame, bar: Frame, gradient: UIGradient, needle: Frame, scale: UIScale }

local charge: Gauge
local revs: Gauge
local flash: Frame
local ring: Frame
local ringBorder: UIStroke
local sparks: { Frame } = {}
local gearBadge: Frame
local gearBorder: UIStroke
local gearScale: UIScale
local gearLabel: TextLabel
local oldGearLabel: TextLabel

-- Il momento esatto della marcia attuale, da 0 a 1 dei giri. Dopo l'ultimo cambio resta quello di prima,
-- così la lancetta non salta.
local idealRevs = 0.8
local quality: Types.ClickQuality = "Good"
local effectSeconds = math.huge
local entranceSeconds = math.huge
-- Dove sta la lancetta: da lì partono le scintille.
local needlePosition = 0
local effectPosition = 0.5
-- Quanto tremano le barre, da 0 a 1.
local shakeAmount = 0
local shownGear = 0

local RaceGauges = {}

local function toColors(stops: { GaugeMotion.Stop }): ColorSequence
	local keypoints = {}
	for index, stop in stops do
		keypoints[index] = ColorSequenceKeypoint.new(stop.position, TONE_COLORS[stop.tone])
	end
	return ColorSequence.new(keypoints)
end

local function createGauge(parent: Instance, name: string, size: UDim2): Gauge
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(0.5, GAUGE_BOTTOM)
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = parent

	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = COLORS.Text
	bar.BorderSizePixel = 0
	bar.Parent = frame
	UIElements.addCorner(bar, 0.4)
	UIElements.addBorder(bar, COLORS.Line)
	local gradient = Instance.new("UIGradient")
	gradient.Parent = bar

	-- Un riflesso in alto: la barra sembra di vetro bombato.
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.AnchorPoint = Vector2.new(0.5, 0)
	shine.Position = UDim2.fromScale(0.5, 0.14)
	shine.Size = UDim2.fromScale(0.95, 0.18)
	shine.BackgroundColor3 = COLORS.Text
	shine.BackgroundTransparency = 0.75
	shine.BorderSizePixel = 0
	shine.Parent = frame
	UIElements.addCorner(shine, 0.5)

	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.ZIndex = 3
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.Size = UDim2.fromScale(0.018, 1.5)
	needle.BackgroundColor3 = COLORS.Text
	needle.BorderSizePixel = 0
	needle.Parent = frame
	UIElements.addCorner(needle, 0.5)
	UIElements.addBorder(needle, COLORS.Line)
	return {
		frame = frame,
		bar = bar,
		gradient = gradient,
		needle = needle,
		scale = UIElements.addScale(frame),
	}
end

local function getShake(): number
	return (math.random() - 0.5) * 2 * GAUGE_SHAKE * shakeAmount
end

local function draw()
	local isCalm = GuiService.ReducedMotionEnabled
	local shake = if isCalm then UDim2.new() else UDim2.fromScale(getShake() / 2, getShake())
	local drop = (1 - GaugeMotion.getEntrance(entranceSeconds)) * ENTRANCE_DROP
	revs.frame.Position = UDim2.fromScale(0.5, GAUGE_BOTTOM + drop) + shake
	charge.frame.Position = UDim2.fromScale(0.5, GAUGE_BOTTOM) + shake

	local bounce = FeedbackMath.getBounceScale(effectSeconds, quality == "Miss")
	revs.scale.Scale = 1 + (bounce - 1) * GAUGE_BOUNCE_SHARE
	gearScale.Scale = bounce

	-- Chi ha chiesto a Roblox meno movimento non riceve lampi né scintille.
	local flashOpacity = if isCalm then 0 else GaugeMotion.getFlashOpacity(effectSeconds)
	flash.Visible = flashOpacity > 0
	flash.BackgroundTransparency = 1 - flashOpacity

	local spread, ringOpacity = GaugeMotion.getRing(effectSeconds)
	ring.Visible = ringOpacity > 0 and quality ~= "Miss" and not isCalm
	local height = revs.frame.AbsoluteSize.Y / math.max(revs.scale.Scale, 0.01)
	ring.Size = UDim2.new(1, spread * 2 * height, 1, spread * 2 * height)
	ringBorder.Transparency = 1 - ringOpacity

	local hasSparks = quality == "Perfect" and not isCalm
	for index, spark in sparks do
		local x, y, size = GaugeMotion.getSpark(index, #sparks, effectSeconds)
		spark.Visible = hasSparks and size > 0
		spark.Position = UDim2.new(effectPosition, x * height, 0.5 + y, 0)
		spark.Size = UDim2.fromScale(0.3 * size, 0.3 * size)
		spark.Rotation = 360 * (1 - size)
	end

	local rise, oldOpacity = GaugeMotion.getOldGear(effectSeconds)
	oldGearLabel.Visible = oldOpacity > 0 and oldGearLabel.Text ~= ""
	oldGearLabel.Position = UDim2.fromScale(0.5 + rise * 0.7, 0.08 - rise * 0.9)
	oldGearLabel.TextTransparency = 1 - oldOpacity
end

local function playEffect(newQuality: Types.ClickQuality, position: number)
	quality = newQuality
	effectPosition = position
	effectSeconds = 0
	local color = QUALITY_COLORS[newQuality]
	flash.BackgroundColor3 = color
	ringBorder.Color = color
	gearBorder.Color = color
end

function RaceGauges.setCharge(holdSeconds: number)
	local share = math.clamp(holdSeconds / RaceConfig.BURN_HOLD_SECONDS, 0, 1)
	charge.needle.Position = UDim2.fromScale(GaugeMotion.getPosition(share, IDEAL_CHARGE), 0.5)
	-- Più il motore è carico, più la barra trema.
	shakeAmount = share ^ 2
end

function RaceGauges.setChargeVisible(isVisible: boolean)
	charge.frame.Visible = isVisible
	if not isVisible then
		shakeAmount = 0
	end
end

-- Il contagiri balza al posto della barra della carica, con lo stesso effetto di un cambio.
function RaceGauges.playLaunch(startQuality: Types.ClickQuality)
	RaceGauges.setChargeVisible(false)
	revs.frame.Visible = true
	entranceSeconds = 0
	oldGearLabel.Text = ""
	playEffect(startQuality, 0.5)
	draw()
end

-- Al click, prima che risponda il server.
function RaceGauges.playShift(shiftQuality: Types.ClickQuality)
	oldGearLabel.Text = gearLabel.Text
	playEffect(shiftQuality, needlePosition)
	draw()
end

-- Numero della marcia e sua zona verde, da 0 a 1 dei giri; nil se non si cambia più.
function RaceGauges.setGear(gear: number, zoneStart: number?, zoneEnd: number?)
	if zoneStart and zoneEnd then
		idealRevs = (zoneStart + zoneEnd) / 2
	end
	if gear ~= shownGear then
		shownGear = gear
		gearLabel.Text = tostring(gear)
	end
	revs.gradient.Color = toColors(GaugeMotion.getGearStops(zoneStart, zoneEnd))
end

-- value va da 0 a 1; a 1 la lancetta trema e la barra diventa rossa.
function RaceGauges.setRevs(value: number)
	local isOnLimiter = value >= 1
	needlePosition = GaugeMotion.getPosition(value, idealRevs)
	local needleShake = if isOnLimiter then math.random() * LIMITER_SHAKE else 0
	revs.needle.Position = UDim2.fromScale(needlePosition - needleShake, 0.5)
	revs.gradient.Enabled = not isOnLimiter
	revs.bar.BackgroundColor3 = if isOnLimiter then COLORS.Danger else COLORS.Text
	shakeAmount = if isOnLimiter then 1 else 0
end

function RaceGauges.hideRevs()
	revs.frame.Visible = false
	shakeAmount = 0
end

-- Va chiamata a ogni fotogramma della corsa.
function RaceGauges.update(frameSeconds: number)
	effectSeconds += frameSeconds
	entranceSeconds += frameSeconds
	draw()
end

-- Riporta tutto com'era prima della partenza.
function RaceGauges.reset()
	effectSeconds = math.huge
	entranceSeconds = math.huge
	shownGear = 0
	gearLabel.Text = ""
	oldGearLabel.Text = ""
	RaceGauges.hideRevs()
	RaceGauges.setCharge(0)
	draw()
end

local function createEffects(parent: Frame)
	flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.ZIndex = 2
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.Parent = parent
	UIElements.addCorner(flash, 0.4)

	ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = parent
	UIElements.addCorner(ring, 0.4)
	ringBorder = UIElements.addBorder(ring, COLORS.Go)

	for index = 1, FeedbackConfig.GAUGE_SPARK_COUNT do
		local spark = Instance.new("Frame")
		spark.Name = "Spark"
		spark.ZIndex = 4
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.SizeConstraint = Enum.SizeConstraint.RelativeYY
		spark.BackgroundColor3 = if index % 2 == 0 then COLORS.Text else QUALITY_COLORS.Perfect
		spark.BorderSizePixel = 0
		spark.Parent = parent
		UIElements.addCorner(spark, 0.3)
		sparks[index] = spark
	end
end

-- La marcia in un tondo sopra il centro della barra.
local function createGearBadge(parent: Frame)
	gearBadge = Instance.new("Frame")
	gearBadge.Name = "Gear"
	gearBadge.AnchorPoint = Vector2.new(0.5, 1)
	gearBadge.Position = UDim2.fromScale(0.5, -0.42)
	gearBadge.Size = UDim2.fromScale(1.5, 1.5)
	gearBadge.SizeConstraint = Enum.SizeConstraint.RelativeYY
	gearBadge.BackgroundColor3 = COLORS.Base
	gearBadge.Parent = parent
	UIElements.addCorner(gearBadge, 0.5)
	gearBorder = UIElements.addBorder(gearBadge, COLORS.Go)
	gearScale = UIElements.addScale(gearBadge)
	gearLabel = UIElements.createLabel(
		gearBadge,
		"Number",
		UDim2.fromScale(0.5, 0.08),
		UDim2.fromScale(0.84, 0.84)
	)
	oldGearLabel = UIElements.createLabel(
		gearBadge,
		"OldNumber",
		UDim2.fromScale(0.5, 0.08),
		UDim2.fromScale(0.84, 0.84)
	)
	-- Senza contorno: sfumando resterebbe solo quello.
	local outline = oldGearLabel:FindFirstChildOfClass("UIStroke")
	if outline then
		outline:Destroy()
	end
end

function RaceGauges.create(parent: Instance)
	charge = createGauge(parent, "ChargeBar", UDim2.fromScale(0.32, 0.05))
	local range = RaceConfig.HOLD_RANGE_SECONDS / RaceConfig.BURN_HOLD_SECONDS
	local function getPosition(offset: number): number
		return GaugeMotion.getPosition(IDEAL_CHARGE + offset * range, IDEAL_CHARGE)
	end
	local good = RaceConfig.GOOD_START_SECONDS / RaceConfig.HOLD_RANGE_SECONDS
	local perfect = RaceConfig.PERFECT_START_SECONDS / RaceConfig.HOLD_RANGE_SECONDS
	charge.gradient.Color = toColors({
		{ position = 0, tone = "Base" },
		{ position = getPosition(-1), tone = "Base" },
		{ position = getPosition(-good), tone = "Good" },
		{ position = getPosition(-perfect), tone = "Perfect" },
		{ position = getPosition(perfect), tone = "Perfect" },
		{ position = getPosition(good), tone = "Good" },
		{ position = 1, tone = "Limit" },
	})
	revs = createGauge(parent, "RevGauge", UDim2.fromScale(0.4, 0.065))
	createEffects(revs.frame)
	createGearBadge(revs.frame)
	RaceGauges.setGear(1, nil, nil)
	RaceGauges.reset()
end

return RaceGauges
