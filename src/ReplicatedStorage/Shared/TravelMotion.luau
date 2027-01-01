--!strict
-- Il viaggio degli eventi molto rari, Razzo Impazzito e Portale Cosmico, istante per istante: metri da
-- disegnare, pose di auto, razzo e portale, e il tunnel. La telecamera segue sempre l'auto. Modulo puro; gli
-- istanti sono in secondi dal verde. Non cambia la corsa: si arriva quando e dove ha deciso il server.

local LuckSceneConfig = require("./LuckSceneConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local Types = require("./Types")

local SPEED_SAMPLE_SECONDS = 1 / 60
local NO_POSE: Types.LuckPose =
	{ lift = 0, side = 0, height = 0, noseDegrees = 0, rollDegrees = 0, turnDegrees = 0 }
-- Quanta parte dell'inseguimento serve per arrivare alla velocità massima, e poi per rallentare.
local RAMP_SHARE = 0.25
-- I tre tempi del tunnel, da 0 a 1: oscillazione, giro completo, oscillazione più piccola.
local LOOP_FROM, LOOP_TO = 0.42, 0.72
local GOLDEN_TURN = 0.618034

local TravelMotion = {}

local function smooth(value: number): number
	local share = math.clamp(value, 0, 1)
	return share ^ 2 * (3 - 2 * share)
end

-- Da 0 a 1 a velocità costante, tranne all'inizio e alla fine: la punta è più bassa che con smooth.
local function getRampShare(share: number): number
	local top = 1 / (1 - RAMP_SHARE)
	if share < RAMP_SHARE then
		return top * share ^ 2 / (2 * RAMP_SHARE)
	elseif share > 1 - RAMP_SHARE then
		return 1 - top * (1 - share) ^ 2 / (2 * RAMP_SHARE)
	end
	return top * (share - RAMP_SHARE / 2)
end

-- Un salto da 0 a 0, alto 1 a metà.
local function arc(share: number): number
	return 4 * share * (1 - share)
end

function TravelMotion.hasTravel(timeline: Types.LuckTimeline?): boolean
	return timeline ~= nil and timeline.travelStartSeconds < math.huge
end

-- true durante l'inseguimento, tra ciò che succede all'auto e l'arrivo.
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

-- Metri a cui disegnare l'auto; run è già arrivata a elapsedSeconds. Con un viaggio la spinta aspetta
-- l'inseguimento e lascia gli ultimi metri per l'atterraggio; senza, è RaceMath.getVisualDistance.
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
	return motorDistance
		+ missing * getRampShare(TravelMotion.getTravelShare(timeline, elapsedSeconds))
end

-- Dove si torna sulla strada, più o meno: lì si prepara il dettaglio mentre si è nel tunnel.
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

-- L'auto alla fine dell'inseguimento col razzo, in cima all'ultimo salto: cade, rimbalza due volte e si
-- ferma a terra.
local function getDropHeight(share: number): number
	if share < 0.5 then
		return LuckSceneConfig.ROCKET_HOP_STUDS * (1 - (share / 0.5) ^ 2)
	elseif share < 0.8 then
		return 9 * arc((share - 0.5) / 0.3)
	end
	return 2.5 * arc(math.min((share - 0.8) / 0.2, 1))
end

-- L'auto trascinata dal razzo, a share da 0 a 1 dell'inseguimento. wobble sono i gradi di cui ondeggia.
local function getHopPose(share: number, wobble: number): Types.LuckPose
	local hops = share * (LuckSceneConfig.ROCKET_HOPS + 0.5)
	local hop = math.floor(hops)
	local hopShare = hops - hop
	-- Il primo salto parte da dove il razzo ha già sollevato l'auto.
	local left = if hop == 0 then 1 - hopShare else 0
	local trick = if hop < LuckSceneConfig.ROCKET_HOPS then 360 * smooth(hopShare) else 0
	local swerve = math.sin(math.pi * LuckSceneConfig.ROCKET_SWERVES * share)
		* math.sin(math.pi * share)
	local lift = LuckSceneConfig.ROCKET_LIFT_STUDS
	local height = LuckSceneConfig.ROCKET_HOP_STUDS * arc(hopShare) + lift * left
	-- Quando tocca terra è dritta: piegata entrerebbe nell'asfalto.
	local roll = wobble * smooth(height / lift)
	return {
		lift = 0,
		side = LuckSceneConfig.ROCKET_SWERVE_STUDS * swerve,
		height = height,
		-- A turno: avvitamento, capriola, piroetta.
		noseDegrees = 10 * left + (if hop % 3 == 1 then trick else 0),
		rollDegrees = roll + (if hop % 3 == 0 then trick else 0),
		turnDegrees = if hop % 3 == 2 then trick else 0,
	}
end

-- Un'oscillazione che parte e finisce ferma, tra from e to.
local function swing(share: number, from: number, to: number): number
	local part = math.clamp((share - from) / (to - from), 0, 1)
	return math.sin(2 * math.pi * part) * math.sin(math.pi * part)
end

-- Dove sta l'auto sulle pareti del tunnel: 0 gradi è il fondo, 180 il soffitto.
local function getTunnelDegrees(share: number): number
	return LuckSceneConfig.TUNNEL_FIRST_SWING_DEGREES * swing(share, 0, LOOP_FROM)
		+ 360 * smooth((share - LOOP_FROM) / (LOOP_TO - LOOP_FROM))
		- LuckSceneConfig.TUNNEL_LAST_SWING_DEGREES * swing(share, LOOP_TO, 1)
end

local function getTunnelPose(share: number): Types.LuckPose
	local degrees = getTunnelDegrees(share)
	local angle = math.rad(degrees)
	local ride = LuckSceneConfig.TUNNEL_RADIUS - LuckSceneConfig.TUNNEL_RIDE_STUDS
	return {
		lift = LuckSceneConfig.TUNNEL_LIFT_STUDS,
		side = ride * math.sin(angle),
		height = LuckSceneConfig.TUNNEL_RADIUS - ride * math.cos(angle),
		noseDegrees = 0,
		rollDegrees = degrees,
		turnDegrees = 0,
	}
end

-- Quante volte l'auto trascinata dal razzo ha già toccato l'asfalto, arrivo compreso.
function TravelMotion.getBounceCount(timeline: Types.LuckTimeline?, elapsedSeconds: number): number
	if
		not timeline
		or timeline.look ~= "Rocket"
		or elapsedSeconds < timeline.travelStartSeconds
	then
		return 0
	end
	local hops = LuckSceneConfig.ROCKET_HOPS
	if elapsedSeconds < timeline.travelEndSeconds then
		local share = TravelMotion.getTravelShare(timeline, elapsedSeconds)
		return math.floor(share * (hops + 0.5))
	end
	local landingShare = (elapsedSeconds - timeline.travelEndSeconds)
		/ (timeline.finishSeconds - timeline.travelEndSeconds)
	return hops + (if landingShare >= 0.5 then 1 else 0) + (if landingShare >= 0.8 then 1 else 0)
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
	local isTravelling = TravelMotion.isTravelling(timeline, elapsedSeconds)
	local travelShare = TravelMotion.getTravelShare(timeline, elapsedSeconds)
	if timeline.look == "Rocket" then
		local dockSeconds = LuckSceneConfig.ROCKET_DOCK_SECONDS
		local roll = LuckSceneConfig.ROCKET_ROLL_DEGREES * math.sin(seconds * 13)
		if isTravelling then
			return getHopPose(travelShare, roll)
		end
		if landingShare >= 0 then
			return {
				lift = 0,
				side = 0,
				height = getDropHeight(landingShare),
				noseDegrees = -12 * math.sin(math.pi * math.min(landingShare / 0.5, 1)),
				rollDegrees = roll * (1 - landingShare),
				turnDegrees = 0,
			}
		end
		local lift = smooth((seconds - dockSeconds) / (introSeconds - dockSeconds))
		return {
			lift = 0,
			side = 0,
			height = LuckSceneConfig.ROCKET_LIFT_STUDS * lift,
			noseDegrees = 10 * lift,
			rollDegrees = roll * lift,
			turnDegrees = 0,
		}
	end
	if isTravelling then
		return getTunnelPose(travelShare)
	end
	if landingShare >= 0 then
		-- Sputata fuori: un giro su sé stessa mentre ricade.
		return {
			lift = 0,
			side = 0,
			height = 5 * arc(math.min(landingShare / 0.6, 1)),
			noseDegrees = 0,
			rollDegrees = 0,
			turnDegrees = 360 * smooth(landingShare / 0.8),
		}
	end
	local pull = smooth(seconds / introSeconds)
	return {
		lift = 0,
		side = 0,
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

-- Quanto è aperto il portale sulla strada, da 0 a 1 (nel tunnel non si vede), e quanto sta davanti all'auto in studs. All'andata le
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

-- Dove sta una cosa che viene incontro all'auto e, passata, ricomincia dal fondo: Z, negativa davanti, e quante
-- volte ha già ricominciato. Dietro la telecamera resta un po' di spazio.
local function getFlow(
	index: number,
	count: number,
	gap: number,
	distance: number
): (number, number)
	local length = count * gap
	local place = index * gap + distance
	return place % length - length + gap, math.floor(place / length)
end

-- Un anello del tunnel: Z rispetto all'auto e quante volte è già passato. Il colore cambia solo quando ricomincia.
function TravelMotion.getTunnelRing(index: number, seconds: number): (number, number)
	return getFlow(
		index,
		LuckSceneConfig.TUNNEL_RING_COUNT,
		LuckSceneConfig.TUNNEL_RING_GAP,
		seconds * LuckSceneConfig.TUNNEL_RING_SPEED
	)
end

-- Una striscia di luce sulla parete: gradi attorno al tunnel, 0 è il fondo, e Z.
function TravelMotion.getTunnelStreak(index: number, seconds: number): (number, number)
	local count = LuckSceneConfig.TUNNEL_STREAK_COUNT
	local z = getFlow(
		index,
		count,
		LuckSceneConfig.TUNNEL_LENGTH / count,
		seconds * LuckSceneConfig.TUNNEL_STREAK_SPEED
	)
	return 360 * (index * GOLDEN_TURN % 1), z
end

-- Un pianeta che sfiora l'auto: gradi attorno al tunnel, distanza dal centro e raggio rispetto a quello del
-- tunnel, e Z. seconds e travelSeconds sono da quanto si è nel tunnel e quanto ci si resta.
function TravelMotion.getTunnelPlanet(
	index: number,
	seconds: number,
	travelSeconds: number
): (number, number, number, number)
	local count = LuckSceneConfig.TUNNEL_PLANET_COUNT
	local speed = LuckSceneConfig.TUNNEL_PLANET_SPEED
	local z, lap = getFlow(index, count, LuckSceneConfig.TUNNEL_LENGTH / count, seconds * speed)
	-- Da una parte o dall'altra di dove sarà l'auto quando si incrociano.
	local carDegrees = getTunnelDegrees(math.clamp((seconds - z / speed) / travelSeconds, 0, 1))
	local near = LuckSceneConfig.TUNNEL_PLANET_NEAR_DEGREES
	local far = LuckSceneConfig.TUNNEL_PLANET_FAR_DEGREES
	local offset = near + (far - near) * ((index + lap * count) * GOLDEN_TURN % 1)
	local side = if (index + lap) % 2 == 0 then 1 else -1
	return carDegrees + side * offset, 0.73, 0.07 + 0.05 * (index % 3) / 2, z
end

return TravelMotion
