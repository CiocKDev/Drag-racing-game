--!strict
-- Sposta modelli di centinaia di pezzi senza rallentare il gioco: i pezzi si saldano a uno solo ancorato, e
-- poi si muove quello. Spostarli uno per uno costa fino a venti volte tanto.

export type Mover = {
	root: BasePart,
	-- Il posto della radice rispetto al pivot.
	rootOffset: CFrame,
	-- Gli elementi con l'attributo Motion o JumpAt, che si muovono anche per conto loro: non si saldano.
	loose: { { instance: PVInstance, offset: CFrame } },
}

local ModelMover = {}

local function weldTo(root: BasePart, part: BasePart)
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	part.Massless = true
	part.Anchored = false
end

-- Un gruppo che si muove per conto suo: i suoi pezzi si saldano alla sua radice, così lo sposta pivotTo.
local function weldGroup(group: Instance)
	local root = group:IsA("Model") and group.PrimaryPart
	if not root then
		return
	end
	for _, instance in group:GetDescendants() do
		if instance:IsA("BasePart") and instance ~= root then
			weldTo(root, instance)
		end
	end
end

-- except è una parte del modello da lasciare stare.
function ModelMover.create(model: Model, except: Instance?): Mover
	local root = model.PrimaryPart :: BasePart
	local pivot = model:GetPivot()
	local mover: Mover = { root = root, rootOffset = pivot:ToObjectSpace(root.CFrame), loose = {} }
	local function visit(parent: Instance)
		for _, instance in parent:GetChildren() do
			if instance == except then
				continue
			end
			local isLoose = instance:GetAttribute("Motion") or instance:GetAttribute("JumpAt")
			if isLoose and instance:IsA("PVInstance") then
				local offset: CFrame = pivot:ToObjectSpace(instance:GetPivot())
				table.insert(mover.loose, { instance = instance, offset = offset })
				weldGroup(instance)
				continue
			end
			if instance:IsA("BasePart") and instance ~= root then
				weldTo(root, instance)
			end
			visit(instance)
		end
	end
	visit(model)
	return mover
end

-- Mette il pivot di un elemento preparato da create. Con un gruppo saldato basta muovere la radice.
function ModelMover.pivotTo(instance: PVInstance, pivot: CFrame)
	local root = instance:IsA("Model") and instance.PrimaryPart
	if root then
		root.CFrame = pivot * root.PivotOffset:Inverse()
	else
		instance:PivotTo(pivot)
	end
end

function ModelMover.moveTo(mover: Mover, pivot: CFrame)
	mover.root.CFrame = pivot * mover.rootOffset
	for _, element in mover.loose do
		ModelMover.pivotTo(element.instance, pivot * element.offset)
	end
end

return ModelMover
