--!strict
-- Copie du personnage d'un joueur, pour les films et pour son corps qui tombe (ChuteController). Rien ne la tient : ni articulations, ni
-- animations. Ce qu'il porte se copie à part, un objet à la fois : Roblox l'envoie parfois en retard.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Attaches = require(ReplicatedStorage.Shared.Film.Attaches)

export type Porte = { Objet: Instance, Part: BasePart, Sur: string, Place: CFrame, Souple: boolean }

local Double = {}

-- Plus rien ne tient ni ne bouge tout seul là-dedans : c'est nous qui plaçons chaque morceau.
function Double.figer(objet: Instance)
	for _, d in objet:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") or d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
end

-- Son corps, sans ce qu'il porte.
function Double.faire(personnage: Model): Model
	local avant = personnage.Archivable
	personnage.Archivable = true
	local double = personnage:Clone()
	personnage.Archivable = avant
	double.Name = "Pilote"
	local h = double:FindFirstChildOfClass("Humanoid")
	if h then -- gardé pour les vêtements
		h.RequiresNeck = false
		h.BreakJointsOnDeath = false
		h.EvaluateStateMachine = false
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	for _, a in double:GetChildren() do
		if a:IsA("Accoutrement") or a:IsA("Tool") then
			a:Destroy()
		end
	end
	Double.figer(double)
	double.PrimaryPart = nil
	return double
end

-- Copie de cet objet porté, avec le morceau du corps qui le tient et sa place dessus. nil : il n'est pas encore là en entier.
function Double.porter(personnage: Model, a: Instance): Porte?
	local anse = a:FindFirstChild("Handle")
	if not (anse and a:IsA("Accoutrement") and a.Parent == personnage) then
		return nil
	end
	a.Archivable, anse.Archivable = true, true
	local copie = a:Clone()
	local part = copie:FindFirstChild("Handle")
	if not (anse:IsA("BasePart") and part and part:IsA("BasePart")) then
		return nil
	end
	local sur, place = Attaches.porter(personnage, anse) -- sur le vrai : la copie n'est attachée à rien
	local souple = part:FindFirstChildWhichIsA("WrapLayer")
	if souple and sur == "Head" then
		-- Une chevelure qui épouse la tête a besoin des articulations : ici elle garde sa forme et suit la tête d'un bloc.
		souple.Enabled = false
		souple = nil
	end
	Double.figer(copie)
	return { Objet = copie, Part = part, Sur = sur, Place = place, Souple = souple ~= nil }
end

return Double
