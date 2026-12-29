--!strict
-- Il conducente: una copia dell'avatar, seduta e immobile, che l'auto si porta dietro. Il personaggio
-- vero intanto resta nell'area nascosta.

-- Altezza in piedi, senza accessori: avatar altissimi o minuscoli arrivano tutti al volante.
local STANDING_HEIGHT = 4.6 -- provvisorio

-- Rotazioni in avanti rispetto alla parte a cui l'arto è attaccato, in gradi. Vale per R15 e R6.
local SEATED_DEGREES: { [string]: number } = {
	LeftUpperLeg = 82,
	RightUpperLeg = 82,
	LeftLowerLeg = -40,
	RightLowerLeg = -40,
	LeftUpperArm = 60,
	RightUpperArm = 60,
	LeftLowerArm = 18,
	RightLowerArm = 18,
	["Left Leg"] = 82,
	["Right Leg"] = 82,
	["Left Arm"] = 70,
	["Right Arm"] = 70,
}

-- Un collegamento tra due parti: offset porta da from a to.
type Link = { from: BasePart, to: BasePart, offset: CFrame }

local DriverModel = {}

local function getOffset(target: BasePart, socket: CFrame, plug: CFrame, isSeated: boolean): CFrame
	local degrees = if isSeated then SEATED_DEGREES[target.Name] or 0 else 0
	-- La rotazione si applica negli assi del corpo: quelli delle giunture cambiano da un avatar all'altro.
	return CFrame.new(socket.Position)
		* CFrame.Angles(math.rad(degrees), 0, 0)
		* socket.Rotation
		* plug:Inverse()
end

local function getLinks(copy: Model, isSeated: boolean): { Link }
	local links: { Link } = {}
	local function addLink(from: BasePart?, to: BasePart?, socket: CFrame, plug: CFrame)
		if from and to then
			local offset = getOffset(to, socket, plug, isSeated)
			table.insert(links, { from = from, to = to, offset = offset })
			table.insert(links, { from = to, to = from, offset = offset:Inverse() })
		end
	end
	for _, joint in copy:GetDescendants() do
		if joint:IsA("JointInstance") then
			addLink(joint.Part0, joint.Part1, joint.C0, joint.C1)
		elseif joint:IsA("WeldConstraint") then
			local from, to = joint.Part0, joint.Part1
			if from and to then
				addLink(from, to, from.CFrame:ToObjectSpace(to.CFrame), CFrame.identity)
			end
		elseif joint:IsA("AnimationConstraint") or joint:IsA("RigidConstraint") then
			local socket, plug = joint.Attachment0, joint.Attachment1
			if socket and plug then
				addLink(
					socket.Parent :: BasePart,
					plug.Parent :: BasePart,
					socket.CFrame,
					plug.CFrame
				)
			end
		end
	end
	return links
end

-- Posizione di ogni parte rispetto a rootPart, seguendo i collegamenti da una parte all'altra.
local function getPositions(rootPart: BasePart, links: { Link }): { [BasePart]: CFrame }
	local positions: { [BasePart]: CFrame } = { [rootPart] = CFrame.identity }
	local queue = { rootPart }
	local index = 1
	while index <= #queue do
		local part = queue[index]
		for _, link in links do
			if link.from == part and not positions[link.to] then
				positions[link.to] = positions[part] * link.offset
				table.insert(queue, link.to)
			end
		end
		index += 1
	end
	return positions
end

-- Altezza del corpo in piedi: cappelli, ali e altri accessori non contano.
local function getStandingHeight(copy: Model, positions: { [BasePart]: CFrame }): number
	local lowest, highest = math.huge, -math.huge
	for part, position in positions do
		if part.Parent == copy and part.Name ~= "HumanoidRootPart" then
			lowest = math.min(lowest, position.Y - part.Size.Y / 2)
			highest = math.max(highest, position.Y + part.Size.Y / 2)
		end
	end
	return if highest > lowest then highest - lowest else STANDING_HEIGHT
end

-- Toglie ciò che si muove, suona o esegue codice: resta solo l'aspetto.
local function cleanUp(copy: Model)
	for _, descendant in copy:GetDescendants() do
		if
			descendant:IsA("LuaSourceContainer")
			or descendant:IsA("Sound")
			or descendant:IsA("Tool")
			or descendant:IsA("ForceField")
			or descendant:IsA("JointInstance")
			or descendant:IsA("Constraint")
			or descendant:IsA("WeldConstraint")
		then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.LocalTransparencyModifier = 0
		end
	end
end

-- La copia dell'avatar seduta in seat, un punto nel mondo rivolto in avanti. nil se il personaggio è
-- incompleto.
function DriverModel.create(character: Model, seat: CFrame): Model?
	local wasArchivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = wasArchivable

	local rootPart = copy:FindFirstChild("HumanoidRootPart")
	local hips = copy:FindFirstChild("LowerTorso") or copy:FindFirstChild("Torso")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if
		not rootPart
		or not rootPart:IsA("BasePart")
		or not hips
		or not hips:IsA("BasePart")
		or not humanoid
	then
		copy:Destroy()
		return nil
	end
	copy.Name = "Driver"
	-- Humanoid resta, perché disegna i vestiti, ma non deve cercare di stare in piedi o morire.
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	local standingHeight = getStandingHeight(copy, getPositions(rootPart, getLinks(copy, false)))
	copy:ScaleTo(copy:GetScale() * STANDING_HEIGHT / standingHeight)
	local positions = getPositions(rootPart, getLinks(copy, true))
	local hipsPosition = positions[hips]
	if not hipsPosition then
		copy:Destroy()
		return nil
	end
	cleanUp(copy)
	local origin = seat * CFrame.new(0, hips.Size.Y / 2, 0) * hipsPosition:Inverse()
	for part, position in positions do
		part.CFrame = origin * position
	end
	-- Una parte non collegata a niente resterebbe ferma dov'era il personaggio.
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("BasePart") and not positions[descendant] then
			descendant:Destroy()
		end
	end
	return copy
end

return DriverModel
