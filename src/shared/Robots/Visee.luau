--!strict
-- Oriente la tourelle et le canon vers une direction du monde, sans dépendre de la tête : la tourelle
-- tourne sur son socle, le canon se lève sur ses tourillons. Calcul pur, testé hors de Roblox.

export type Mesures = { PivotTourelle: Vector3, InclinaisonTourelle: number, Tourillon: Vector3 }
export type Reglages = { Vitesse: number, Bas: number, Haut: number, OeilHauteur: number, OeilAvance: number }
export type Resultat = { Tourelle: CFrame, Canon: CFrame, Oeil: Vector3 }

local Visee = {}
Visee.__index = Visee

local TAU = 2 * math.pi

local function direction(lacet: number, site: number): Vector3
	return Vector3.new(-math.sin(lacet) * math.cos(site), math.sin(site), -math.cos(lacet) * math.cos(site))
end

-- `mesures.PivotTourelle` : déjà réduit comme la tête (Arachnide.ReduireTete).
function Visee.new(mesures: Mesures, reglages: Reglages, lacet: number)
	return setmetatable({ mesures = mesures, reglages = reglages, lacet = lacet, site = 0.1 }, Visee)
end

-- Avance vers la visée voulue (lacet et site dans le monde, en radians) à la vitesse de la tourelle.
function Visee.avancer(self: any, tete: CFrame, lacetVoulu: number, siteVoulu: number, dt: number): Resultat
	local m: Mesures, r: Reglages = self.mesures, self.reglages
	local maximum = r.Vitesse * dt
	local lisse = 1 - math.exp(-16 * dt)
	local reste = (lacetVoulu - self.lacet + math.pi) % TAU - math.pi
	self.lacet = (self.lacet + math.clamp(reste * lisse, -maximum, maximum)) % TAU
	self.site += math.clamp((siteVoulu - self.site) * lisse, -maximum, maximum)

	local socle = tete * CFrame.new(m.PivotTourelle) * CFrame.Angles(m.InclinaisonTourelle, 0, 0)
	local vise = socle:VectorToObjectSpace(direction(self.lacet, self.site))
	local tourelle = socle * CFrame.Angles(0, math.atan2(-vise.X, -vise.Z), 0)
	local levee = math.clamp(math.asin(math.clamp(vise.Y, -1, 1)), r.Bas, r.Haut)
	return {
		Tourelle = tourelle,
		Canon = tourelle * CFrame.new(m.Tourillon) * CFrame.Angles(levee, 0, 0),
		-- L'œil suit le regard et non la tourelle : on voit le canon rattraper la visée.
		Oeil = socle.Position + Vector3.new(0, r.OeilHauteur, 0) + direction(lacetVoulu, 0) * r.OeilAvance,
	}
end

return Visee
