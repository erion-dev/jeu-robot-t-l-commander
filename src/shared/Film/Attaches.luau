--!strict
-- Comment les morceaux d'un personnage Roblox tiennent ensemble. Les anciens sont soudés, les récents ont des contraintes entre deux
-- attaches, parfois rangées dans un os. Pur, testé hors de Roblox.

local Attaches = {}

-- Pièce qui porte cette attache.
function Attaches.piece(attache: Instance?): BasePart?
	local p = attache and attache.Parent
	while p and not p:IsA("BasePart") do
		p = p.Parent
	end
	return p :: BasePart?
end

-- Place de cette attache dans sa pièce, au repos.
function Attaches.dans(attache: Attachment): CFrame
	local place = attache.CFrame
	local p = attache.Parent
	while p and p:IsA("Attachment") do
		place = p.CFrame * place
		p = p.Parent
	end
	return place
end

-- Attache de ce nom dans cette pièce.
function Attaches.chercher(piece: Instance, nom: string): Attachment?
	for _, d in piece:GetDescendants() do
		if d.Name == nom and d:IsA("Attachment") then
			return d
		end
	end
	return nil
end

-- Sur quel morceau du corps tient cet accessoire, et à quelle place. Répond toujours : personne ne perd ses cheveux.
function Attaches.porter(personnage: Instance, anse: BasePart): (string, CFrame)
	local function corps(p: Instance?): BasePart?
		return if p and p ~= anse and p.Parent == personnage and p:IsA("BasePart") then p else nil
	end
	-- 1. Ce qui le tient pour de vrai.
	for _, d in anse:GetDescendants() do
		if d:IsA("RigidConstraint") then
			local a, b = d.Attachment0, d.Attachment1
			if a and b then
				if corps(Attaches.piece(b)) then
					a, b = b, a
				end
				local sur = corps(Attaches.piece(a))
				if sur and Attaches.piece(b) == anse then
					return sur.Name, Attaches.dans(a) * Attaches.dans(b):Inverse()
				end
			end
		elseif d:IsA("JointInstance") then
			local a, b = corps(d.Part0), corps(d.Part1)
			if a and d.Part1 == anse then
				return a.Name, d.C0 * d.C1:Inverse()
			elseif b and d.Part0 == anse then
				return b.Name, d.C1 * d.C0:Inverse()
			end
		elseif d:IsA("WeldConstraint") then
			local sur = corps(d.Part0) or corps(d.Part1)
			if sur then
				return sur.Name, (sur.CFrame:ToObjectSpace(anse.CFrame))
			end
		end
	end
	-- 2. Pas encore fixé : l'attache du même nom sur le corps (HairAttachment, HatAttachment...).
	for _, d in anse:GetDescendants() do
		if d:IsA("Attachment") then
			for _, p in personnage:GetChildren() do
				local sur = corps(p)
				local a = if sur then Attaches.chercher(sur, d.Name) else nil
				if sur and a then
					return sur.Name, Attaches.dans(a) * Attaches.dans(d):Inverse()
				end
			end
		end
	end
	-- 3. Très vieux chapeau : sur la tête, à la place qu'il donne lui-même.
	local vieux = anse.Parent
	local tete = corps(personnage:FindFirstChild("Head"))
	local haut = if tete then tete.Size.Y / 2 else 0.5
	return "Head", CFrame.new(0, haut, 0) * (if vieux and vieux:IsA("Accoutrement") then vieux.AttachmentPoint:Inverse() else CFrame.identity)
end

return Attaches
