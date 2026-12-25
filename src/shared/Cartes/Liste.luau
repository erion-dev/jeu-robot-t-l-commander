--!strict
-- Toutes les cartes. `Hangar` est celle où l'on arrive ; on se bat dans les autres.

local Plan = require(script.Parent.Plan)

local Liste = {
	Ordre = { "Hangar", "Arene", "Casse", "Fonderie", "Entrepot", "Abysses", "Niveau0", "Banquise", "Gare", "Usine", "Tempete", "Lune" },
	Accueil = "Hangar",
}

Liste.Cartes = {
	Hangar = require(script.Parent.Hangar),
	Arene = require(script.Parent.Arene),
	Casse = require(script.Parent.Casse),
	Fonderie = require(script.Parent.Fonderie),
	Entrepot = require(script.Parent.Entrepot),
	Abysses = require(script.Parent.Abysses),
	Niveau0 = require(script.Parent.Niveau0),
	Banquise = require(script.Parent.Banquise),
	Gare = require(script.Parent.Gare),
	Usine = require(script.Parent.Usine),
	Tempete = require(script.Parent.Tempete),
	Lune = require(script.Parent.Lune),
} :: { [string]: Plan.Carte }

-- Carte où se trouve ce point du monde.
function Liste.ici(point: Vector3): Plan.Carte
	local choix, record = Liste.Cartes[Liste.Accueil], math.huge
	for _, c in Liste.Cartes do
		local loin = (point - c.Centre).Magnitude
		if loin < record then
			choix, record = c, loin
		end
	end
	return choix
end

-- Ce point du monde est-il sur cette carte ? Ne pas comparer à une distance fixe : les cartes grandissent.
function Liste.dessus(c: Plan.Carte, point: Vector3): boolean
	return Liste.ici(point) == c
end

return Liste
