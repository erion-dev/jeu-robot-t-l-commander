--!strict
-- Le vote du serveur, par cycle : d'abord le mode, puis l'arène parmi quelques-unes tirées au sort, puis la partie, puis on recommence. Règles
-- pures, communes au serveur (VoteService, qui compte) et à la barre du bas de l'écran (VoteController).
-- Le cycle tourne tout seul. Personne n'a voté pour un mode : il repart sans rien lancer. Tout le monde a voté : l'étape se ferme aussitôt.
-- Chacun dit aussi s'il veut des robots IA ; ce choix lui reste d'un cycle à l'autre.

local Difficultes = require(script.Parent.Robots.Difficultes)
local Liste = require(script.Parent.Cartes.Liste)
local Modes = require(script.Parent.Modes)

export type Quoi = "Mode" | "Carte" | "Robots"
export type Voix = { Mode: string?, Carte: string?, Robots: number } -- `Robots` : 0 sans, sinon leur niveau
export type Resultat = { Mode: string, Carte: string, Robots: number }

local Vote = {
	Duree = { Mode = 16, Carte = 13 }, -- secondes de chaque étape
	Presse = 1.6, -- tout le monde a voté
	Propose = 6, -- arènes au choix dans un cycle
	Modes = {} :: { string },
	Cartes = {} :: { string },
	Robots = { 0 } :: { number }, -- sans robots d'abord : ils ne viennent que si on les choisit
}
for _, mode in Modes.Liste do
	if mode.Cle ~= "Libre" then
		table.insert(Vote.Modes, mode.Cle)
	end
end
for _, nom in Liste.Ordre do
	if #Liste.Cartes[nom].Departs > 0 then
		table.insert(Vote.Cartes, nom)
	end
end
for i in Difficultes do
	table.insert(Vote.Robots, i)
end

-- Ce choix est-il permis à cette étape ? `proposees` : les arènes de ce cycle. Les robots se choisissent à tout moment du vote.
function Vote.permis(etape: string, quoi: any, choix: any, proposees: { string }): boolean
	if quoi == "Robots" then
		return table.find(Vote.Robots, choix) ~= nil
	elseif quoi ~= etape then
		return false
	end
	return table.find(if quoi == "Mode" then Vote.Modes else proposees, choix) ~= nil
end

-- Les arènes du cycle, tirées d'un paquet : on les voit toutes avant d'en revoir une. `paquet` : ce qui reste du précédent, modifié ici.
-- `tirer(n)` : un nombre au hasard de 1 à n.
function Vote.proposer(paquet: { string }, tirer: (number) -> number): { string }
	local choix: { string } = {}
	local voulu = math.min(Vote.Propose, #Vote.Cartes)
	while #choix < voulu do
		if #paquet == 0 then
			for _, nom in Vote.Cartes do
				if not table.find(choix, nom) then
					table.insert(paquet, nom)
				end
			end
		end
		table.insert(choix, table.remove(paquet, tirer(#paquet)) :: string)
	end
	-- Toujours dans le même ordre à l'écran : on retrouve ses arènes.
	table.sort(choix, function(a: string, b: string): boolean
		return (table.find(Vote.Cartes, a) :: number) < (table.find(Vote.Cartes, b) :: number)
	end)
	return choix
end

-- Voix de chaque choix : Mode_Duel = 2, Carte_Arene = 1, Robots_0 = 3...
function Vote.compter(voix: { Voix }): { [string]: number }
	local n: { [string]: number } = {}
	for _, v in voix do
		for quoi, choix in v :: any do
			local cle = `{quoi}_{choix}`
			n[cle] = (n[cle] or 0) + 1
		end
	end
	return n
end

-- Ce qui a le plus de voix ; à égalité, un de ceux-là au hasard ; nil si personne n'a rien dit.
function Vote.gagnant(voix: { Voix }, quoi: Quoi, choix: { any }, tirer: (number) -> number): any?
	local n = Vote.compter(voix)
	local premiers, record = {}, 0
	for _, x in choix do
		local v = n[`{quoi}_{x}`] or 0
		if v > record then
			premiers, record = { x }, v
		elseif v == record and v > 0 then
			table.insert(premiers, x)
		end
	end
	return if #premiers > 0 then premiers[tirer(#premiers)] else nil
end

return Vote
