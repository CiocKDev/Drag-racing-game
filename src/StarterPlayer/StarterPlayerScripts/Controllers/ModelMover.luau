--!strict
-- Sposta modelli di centinaia di pezzi senza rallentare il gioco: i pezzi si saldano a uno solo ancorato, e
-- poi si muove quello. Spostarli uno per uno costa fino a venti volte tanto.

export type Mover = {
	root: BasePart,
	-- Il posto della radice rispetto al pivot.
	rootOffset: CFrame,
	-- Gli elementi con l'attributo Motion, che si muovono anche per conto loro: non si saldano.
	loose: { { instance: PVInstance, offset: CFrame } },
}

local ModelMover = {}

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
			if instance:GetAttribute("Motion") and instance:IsA("PVInstance") then
				local offset: CFrame = pivot:ToObjectSpace(instance:GetPivot())
				table.insert(mover.loose, { instance = instance, offset = offset })
				continue
			end
			if instance:IsA("BasePart") and instance ~= root then
				local weld = Instance.new("Weld")
				weld.Part0 = root
				weld.Part1 = instance
				weld.C0 = root.CFrame:ToObjectSpace(instance.CFrame)
				weld.Parent = instance
				instance.Massless = true
				instance.Anchored = false
			end
			visit(instance)
		end
	end
	visit(model)
	return mover
end

function ModelMover.moveTo(mover: Mover, pivot: CFrame)
	mover.root.CFrame = pivot * mover.rootOffset
	for _, element in mover.loose do
		element.instance:PivotTo(pivot * element.offset)
	end
end

return ModelMover
