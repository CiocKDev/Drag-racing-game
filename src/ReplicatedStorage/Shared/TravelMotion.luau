--!strict
-- Il viaggio degli eventi molto rari, Razzo Impazzito e Portale Cosmico, istante per istante: metri da
-- disegnare, pose di auto, razzo e portale, mappa in miniatura e sua telecamera. Modulo puro; gli istanti
-- sono in secondi dal verde. Non cambia la corsa: si arriva quando e dove ha deciso il server.

local CameraConfig = require("./CameraConfig")
local CameraMotion = require("./CameraMotion")
local LuckSceneConfig = require("./LuckSceneConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

local SPEED_SAMPLE_SECONDS = 1 / 60
local NO_POSE: Types.LuckPose = { height = 0, noseDegrees = 0, rollDegrees = 0, turnDegrees = 0 }

local TravelMotion = {}

local function smooth(value: number): number
	local share = math.clamp(value, 0, 1)
	return share ^ 2 * (3 - 2 * share)
end

-- Un salto da 0 a 0, alto 1 a metà.
local function arc(share: number): number
	return 4 * share * (1 - share)
end

function TravelMotion.hasTravel(timeline: Types.LuckTimeline?): boolean
	return timeline ~= nil and timeline.travelStartSeconds < math.huge
end

-- true mentre si vede la mappa intera.
function TravelMotion.isTravelling(timeline: Types.LuckTimeline?, elapsedSeconds: number): boolean
	return timeline ~= nil
		and elapsedSeconds >= timeline.travelStartSeconds
		and elapsedSeconds < timeline.travelEndSeconds
end

-- A che punto è il viaggio, da 0 a 1.
function TravelMotion.getTravelShare(timeline: Types.LuckTimeline, elapsedSeconds: number): number
	if timeline.travelStartSeconds == math.huge then
		return 0
	end
	local seconds = timeline.travelEndSeconds - timeline.travelStartSeconds
	return math.clamp((elapsedSeconds - timeline.travelStartSeconds) / seconds, 0, 1)
end

-- Quanti metri al secondo fa ancora il motore quando l'evento finisce: si arriva a quella velocità, così la
-- frenata che segue non ha strappi.
local function getArrivalSpeed(run: Types.Run, finishSeconds: number): number
	local finishedRun = table.clone(run)
	RaceMath.advance(finishedRun, RaceConfig.DURATION_SECONDS)
	local meters = RaceMath.getMotorDistance(finishedRun, finishSeconds + SPEED_SAMPLE_SECONDS)
		- RaceMath.getMotorDistance(finishedRun, finishSeconds)
	return math.max(meters / SPEED_SAMPLE_SECONDS, 0)
end

-- Metri a cui disegnare l'auto; run è già arrivata a elapsedSeconds. Con un viaggio la spinta aspetta che si
-- veda la mappa e lascia gli ultimi metri per l'atterraggio; senza, è RaceMath.getVisualDistance.
function TravelMotion.getDistance(
	run: Types.Run,
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number
): number
	if
		not timeline
		or timeline.travelStartSeconds == math.huge
		or elapsedSeconds >= timeline.finishSeconds
		or elapsedSeconds < timeline.sceneStartSeconds
	then
		return RaceMath.getVisualDistance(run, elapsedSeconds)
	end
	local motorDistance = RaceMath.getMotorDistance(run, elapsedSeconds)
	if elapsedSeconds < timeline.travelStartSeconds then
		return motorDistance
	end
	local landingSeconds = timeline.finishSeconds - timeline.travelEndSeconds
	local arrivalSpeed = getArrivalSpeed(run, timeline.finishSeconds)
	local arrivalMeters = arrivalSpeed * landingSeconds
	local landingMeters = math.max(timeline.landingMeters, arrivalMeters)
	local secondsLeft = math.min(timeline.finishSeconds - elapsedSeconds, landingSeconds)
	local metersLeft = arrivalSpeed * secondsLeft
		+ (landingMeters - arrivalMeters) * (secondsLeft / landingSeconds) ^ 2
	local missing = math.max(timeline.goalDistance - metersLeft - motorDistance, 0)
	return motorDistance + missing * smooth(TravelMotion.getTravelShare(timeline, elapsedSeconds))
end

-- Dove si torna sulla strada, più o meno: lì si prepara il dettaglio durante il viaggio.
function TravelMotion.getLandingDistance(timeline: Types.LuckTimeline): number
	return math.max(timeline.goalDistance - timeline.landingMeters, 0)
end

-- Quanto il cielo è già quello dell'evento, da 0 a 1.
function TravelMotion.getSkyShare(timeline: Types.LuckTimeline?, elapsedSeconds: number): number
	if not timeline or not timeline.sky or timeline.travelStartSeconds == math.huge then
		return 0
	end
	if elapsedSeconds >= timeline.travelEndSeconds then
		local seconds = elapsedSeconds - timeline.travelEndSeconds
		return 1 - smooth(seconds / LuckSceneConfig.SKY_BACK_SECONDS)
	end
	local suspenseSeconds = timeline.landSeconds - timeline.shiftSeconds
	local first = LuckSceneConfig.SKY_FIRST_SHARE
	local progress = (elapsedSeconds - timeline.shiftSeconds) / suspenseSeconds
	return smooth((progress - first) / (1 - first))
end

-- La musica tace da quando il cielo inizia a cambiare fino al ritorno sulla strada.
function TravelMotion.isMusicStopped(timeline: Types.LuckTimeline?, elapsedSeconds: number): boolean
	return timeline ~= nil
		and elapsedSeconds < timeline.travelEndSeconds
		and TravelMotion.getSkyShare(timeline, elapsedSeconds) > 0
end

-- Quanto la telecamera si è alzata dalla strada, da 0 a 1: prima del viaggio sale, dopo riscende.
function TravelMotion.getRiseShare(timeline: Types.LuckTimeline?, elapsedSeconds: number): number
	if not timeline or timeline.travelStartSeconds == math.huge then
		return 0
	end
	if elapsedSeconds >= timeline.travelEndSeconds then
		local seconds = elapsedSeconds - timeline.travelEndSeconds
		return 1 - smooth(seconds / LuckSceneConfig.FALL_SECONDS)
	end
	local seconds = elapsedSeconds - timeline.travelStartSeconds
	return smooth(1 + seconds / LuckSceneConfig.RISE_SECONDS)
end

-- true se si può guardare la scena di un avversario senza perdere niente della propria corsa: la marcia non
-- si cambia più, il proprio numero si è letto e la propria scena è finita. ownRun è nil prima del via.
function TravelMotion.canWatchOther(
	ownRun: Types.Run?,
	ownTimeline: Types.LuckTimeline?,
	elapsedSeconds: number
): boolean
	if not ownRun or elapsedSeconds < 0 then
		return false
	end
	if not ownRun.hasStarted then
		return true
	end
	if not ownTimeline or ownTimeline.landSeconds == math.huge then
		return false
	end
	local freeSeconds = math.max(
		ownTimeline.landSeconds + LuckSceneConfig.OWN_NUMBER_SECONDS,
		ownTimeline.normalSeconds,
		ownTimeline.sceneEndSeconds
	)
	return elapsedSeconds >= freeSeconds
end

-- true se di questa scena c'è ancora abbastanza da vedere per iniziare a guardarla, e, se la si guarda già,
-- finché l'auto non è arrivata.
function TravelMotion.isWorthWatching(
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number,
	isWatching: boolean
): boolean
	if not timeline or timeline.travelStartSeconds == math.huge then
		return false
	end
	local endSeconds = if isWatching
		then timeline.finishSeconds + LuckSceneConfig.WATCH_AFTER_SECONDS
		else timeline.travelEndSeconds - LuckSceneConfig.WATCH_MIN_SECONDS
	return elapsedSeconds >= timeline.sceneStartSeconds and elapsedSeconds < endSeconds
end

-- L'auto dopo il viaggio col razzo: cade, rimbalza due volte e si ferma a terra.
local function getDropHeight(share: number): number
	if share < 0.5 then
		return LuckSceneConfig.ROCKET_DROP_STUDS * (1 - (share / 0.5) ^ 2)
	elseif share < 0.8 then
		return 9 * arc((share - 0.5) / 0.3)
	end
	return 2.5 * arc(math.min((share - 0.8) / 0.2, 1))
end

-- Di quanto l'evento sposta l'auto dalla sua corsia.
function TravelMotion.getCarPose(
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number
): Types.LuckPose
	if
		not timeline
		or timeline.travelStartSeconds == math.huge
		or elapsedSeconds <= timeline.sceneStartSeconds
		or elapsedSeconds >= timeline.finishSeconds
	then
		return NO_POSE
	end
	local seconds = elapsedSeconds - timeline.sceneStartSeconds
	local introSeconds = timeline.travelStartSeconds - timeline.sceneStartSeconds
	local landingShare = (elapsedSeconds - timeline.travelEndSeconds)
		/ (timeline.finishSeconds - timeline.travelEndSeconds)
	if timeline.look == "Rocket" then
		local dockSeconds = LuckSceneConfig.ROCKET_DOCK_SECONDS
		local roll = LuckSceneConfig.ROCKET_ROLL_DEGREES * math.sin(seconds * 13)
		if landingShare >= 0 then
			return {
				height = getDropHeight(landingShare),
				noseDegrees = -12 * math.sin(math.pi * math.min(landingShare / 0.5, 1)),
				rollDegrees = roll * (1 - landingShare),
				turnDegrees = 0,
			}
		end
		local lift = smooth((seconds - dockSeconds) / (introSeconds - dockSeconds))
		return {
			height = LuckSceneConfig.ROCKET_LIFT_STUDS * lift,
			noseDegrees = 10 * lift,
			rollDegrees = roll * lift,
			turnDegrees = 0,
		}
	end
	if landingShare >= 0 then
		-- Sputata fuori: un giro su sé stessa mentre ricade.
		return {
			height = 5 * arc(math.min(landingShare / 0.6, 1)),
			noseDegrees = 0,
			rollDegrees = 0,
			turnDegrees = 360 * smooth(landingShare / 0.8),
		}
	end
	local pull = smooth(seconds / introSeconds)
	return {
		height = 3 * pull,
		noseDegrees = -5 * pull,
		rollDegrees = 5 * pull * math.sin(seconds * 17),
		turnDegrees = 0,
	}
end

-- Il razzo rispetto al punto del tetto a cui si aggancia: altezza, nil se non si vede, Z e gradi di cui gira
-- su sé stesso.
function TravelMotion.getRocketPose(
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number
): (number?, number, number)
	if
		not timeline
		or timeline.look ~= "Rocket"
		or elapsedSeconds < timeline.sceneStartSeconds
		or elapsedSeconds >= timeline.finishSeconds
	then
		return nil, 0, 0
	end
	local dockSeconds = LuckSceneConfig.ROCKET_DOCK_SECONDS
	local far = 1 - math.min((elapsedSeconds - timeline.sceneStartSeconds) / dockSeconds, 1)
	local landingSeconds = timeline.finishSeconds - timeline.travelEndSeconds
	local leaveSeconds = elapsedSeconds
		- timeline.travelEndSeconds
		- landingSeconds * LuckSceneConfig.ROCKET_LEAVE_SHARE
	if leaveSeconds > 0 then
		local speed = LuckSceneConfig.ROCKET_LEAVE_SPEED
		return speed * leaveSeconds, -speed * 1.4 * leaveSeconds, 540 * leaveSeconds
	end
	return LuckSceneConfig.ROCKET_START_HEIGHT * far ^ 2,
		LuckSceneConfig.ROCKET_START_Z * far ^ 2,
		540 * far
end

-- Quanto è aperto il portale sulla strada, da 0 a 1, e quanto sta davanti all'auto in studs. All'andata le
-- viene incontro; al ritorno resta fermo dove si è aperto e Z non conta.
function TravelMotion.getPortalPose(
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number
): (number, number)
	if
		not timeline
		or timeline.look ~= "Portal"
		or elapsedSeconds < timeline.sceneStartSeconds
		or TravelMotion.isTravelling(timeline, elapsedSeconds)
	then
		return 0, 0
	end
	if elapsedSeconds >= timeline.travelEndSeconds then
		local seconds = elapsedSeconds - timeline.travelEndSeconds
		return 1 - smooth(seconds / LuckSceneConfig.PORTAL_CLOSE_SECONDS), 0
	end
	local seconds = elapsedSeconds - timeline.sceneStartSeconds
	local introSeconds = timeline.travelStartSeconds - timeline.sceneStartSeconds
	return smooth(seconds / LuckSceneConfig.PORTAL_OPEN_SECONDS),
		LuckSceneConfig.PORTAL_START_Z * (1 - smooth(seconds / introSeconds))
end

function TravelMotion.getPortalPieceCount(): number
	return LuckSceneConfig.PORTAL_RING_PIECES
		+ LuckSceneConfig.PORTAL_ARM_COUNT * LuckSceneConfig.PORTAL_ARM_PIECES
end

-- Un pezzo luminoso del portale, che ha raggio 1 e centro nell'origine: X, Y, gradi di cui è inclinato, colore
-- da 0 a 1 e grandezza. I primi PORTAL_RING_PIECES fanno il bordo, gli altri il vortice dentro.
function TravelMotion.getPortalPiece(
	index: number,
	seconds: number
): (number, number, number, number, number)
	local ringCount = LuckSceneConfig.PORTAL_RING_PIECES
	local turns = seconds * LuckSceneConfig.PORTAL_TURNS_PER_SECOND
	if index <= ringCount then
		local share = index / ringCount
		local angle = 2 * math.pi * (share + turns * 0.5)
		return math.cos(angle), math.sin(angle), math.deg(angle), (share + turns) % 1, 1
	end
	local place = index - ringCount - 1
	local arm = place % LuckSceneConfig.PORTAL_ARM_COUNT
	local depth = (math.floor(place / LuckSceneConfig.PORTAL_ARM_COUNT) + 1)
		/ (LuckSceneConfig.PORTAL_ARM_PIECES + 1)
	-- Più vicino al centro, più è avvitato.
	local angle = 2 * math.pi * (arm / LuckSceneConfig.PORTAL_ARM_COUNT + 0.6 * depth - turns)
	return math.cos(angle) * depth,
		math.sin(angle) * depth,
		math.deg(angle) + 20,
		(depth * 0.4 + turns) % 1,
		0.35 + 0.65 * depth
end

function TravelMotion.getMapLength(): number
	return #ZoneConfig.ZONES * LuckSceneConfig.MAP_ZONE_STUDS
end

-- Dove inizia una zona sulla mappa in miniatura, che va da sinistra a destra ed è centrata sull'origine.
function TravelMotion.getMapZoneX(zoneIndex: number): number
	return (zoneIndex - 1) * LuckSceneConfig.MAP_ZONE_STUDS - TravelMotion.getMapLength() / 2
end

-- Dove sta un punto della strada sulla mappa in miniatura.
function TravelMotion.getMapX(distance: number): number
	local zoneIndex = ZoneConfig.getZoneIndexAt(distance)
	local share = (distance - ZoneConfig.getZoneStart(zoneIndex))
		/ ZoneConfig.ZONES[zoneIndex].length
	return TravelMotion.getMapZoneX(zoneIndex)
		+ math.clamp(share, 0, 1) * LuckSceneConfig.MAP_ZONE_STUDS
end

-- Quanti rimbalzi fa il razzo: circa uno per zona.
function TravelMotion.getHopCount(fromX: number, toX: number): number
	return math.clamp(
		math.round((toX - fromX) / LuckSceneConfig.MAP_ZONE_STUDS),
		LuckSceneConfig.MAP_MIN_HOPS,
		LuckSceneConfig.MAP_MAX_HOPS
	)
end

-- L'auto in miniatura quando il viaggio è a share, da 0 a 1: rimbalza tra le zone o passa nel portale.
function TravelMotion.getToyPose(
	look: Types.LuckLook?,
	share: number,
	fromX: number,
	toX: number
): Types.MapToyPose
	local progress = smooth(share)
	local x = fromX + (toX - fromX) * progress
	if look == "Portal" then
		return {
			x = x,
			height = LuckSceneConfig.MAP_ARC_STUDS * arc(progress),
			noseDegrees = 0,
			rollDegrees = 0,
			isHidden = share > LuckSceneConfig.MAP_HIDDEN_FROM
				and share < LuckSceneConfig.MAP_HIDDEN_TO,
			hopCount = 0,
		}
	end
	local hopCount = TravelMotion.getHopCount(fromX, toX)
	local hops = progress * hopCount
	local hopShare = hops - math.floor(hops)
	local hopStuds = math.max((toX - fromX) / hopCount, 1)
	-- La pendenza del salto: il muso segue la strada che fa in aria.
	local slope = LuckSceneConfig.MAP_HOP_STUDS * 4 * (1 - 2 * hopShare) / hopStuds
	local isMoving = share > 0 and share < 1
	return {
		x = x,
		height = LuckSceneConfig.MAP_HOP_STUDS * arc(hopShare),
		noseDegrees = if isMoving then math.clamp(math.deg(math.atan(slope)), -50, 50) else 0,
		rollDegrees = 360 * smooth(hopShare),
		isHidden = false,
		hopCount = math.floor(hops),
	}
end

-- La telecamera sulla mappa in miniatura: parte vicino all'auto, si allontana finché si vede tutta la strada e
-- alla fine torna su di lei. aspect è larghezza dello schermo diviso altezza.
function TravelMotion.getMapShot(
	seconds: number,
	travelSeconds: number,
	toyX: number,
	aspect: number,
	fieldOfViewDegrees: number
): Types.CameraShot
	local close = table.clone(CameraConfig.MAP)
	close.x += toyX
	close.lookX += toyX
	local halfWidth = TravelMotion.getMapLength() / 2 * LuckSceneConfig.MAP_MARGIN
	local distance = halfWidth / (aspect * math.tan(math.rad(fieldOfViewDegrees / 2)))
		+ LuckSceneConfig.MAP_WIDTH_STUDS / 2
	local whole: Types.CameraShot = {
		x = 0,
		y = distance * LuckSceneConfig.MAP_CAMERA_RISE,
		z = distance,
		lookX = 0,
		lookY = LuckSceneConfig.MAP_HOP_STUDS / 2,
		lookZ = 0,
	}
	local out = smooth(seconds / LuckSceneConfig.MAP_ZOOM_OUT_SECONDS)
	local back = smooth(1 + (seconds - travelSeconds) / LuckSceneConfig.MAP_ZOOM_IN_SECONDS)
	return CameraMotion.mix(close, whole, out * (1 - back))
end

return TravelMotion
