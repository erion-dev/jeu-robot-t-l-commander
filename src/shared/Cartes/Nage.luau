--!strict
-- Ce qui nage en rond autour du centre d'une carte (pièces « Ronde » de Plan), le nez en avant, et la queue qui y est accrochée
-- (« Queue » : elle suit la pièce posée juste avant). Calcul pur, testé hors de Roblox.

local Nage = {}

export type Nageur = { Cadre: CFrame, Centre: CFrame, Phase: number, Gros: boolean }

-- Où est ce nageur à cet instant. Un gros nage droit, un petit frétille.
function Nage.place(n: Nageur, t: number): CFrame
	local rayon = math.max(((n.Cadre.Position - n.Centre.Position) * Vector3.new(1, 0, 1)).Magnitude, 1)
	local angle = CFrame.Angles(0, t * (if rayon > 160 then 9 else 7) / rayon, 0)
	local fretille = CFrame.new(0, math.sin(t * 0.8 + n.Phase) * 0.6, 0) * CFrame.Angles(0, if n.Gros then 0 else math.sin(t * 5 + n.Phase) * 0.14, 0)
	return n.Centre * angle * n.Centre:ToObjectSpace(n.Cadre) * fretille
end

-- Où est sa queue, posée en `cadre` au départ : toujours au bout du corps, elle bat de haut en bas.
function Nage.queue(corps: Nageur, cadre: CFrame, t: number): CFrame
	return Nage.place(corps, t) * corps.Cadre:ToObjectSpace(cadre) * CFrame.Angles(math.sin(t * 1.15) * 0.3, 0, 0)
end

return Nage
