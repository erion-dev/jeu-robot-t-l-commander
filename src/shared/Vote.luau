--!strict
-- Le vote du serveur : tout le monde choisit le mode, l'arène et les robots IA de la prochaine partie. Règles pures, communes au serveur
-- (VoteService, qui compte) et au menu.
-- Un cycle : le premier vote lance le compte à rebours ; à la fin, ou dès que tout le monde a voté, la partie se prépare dans l'arène gagnante.
-- La rejoint qui veut, quand il veut. Son résultat à l'écran, le vote suivant est déjà lancé. Si personne ne vote, on attend.

local Difficultes = require(script.Parent.Robots.Difficultes)
local Liste = require(script.Parent.Cartes.Liste)
local Modes = require(script.Parent.Modes)

export type Voix = { Mode: string, Carte: string, Robots: number } -- `Robots` : 0 sans, sinon leur niveau

local Vote = {
	Duree = 20, -- secondes, à partir du premier vote
	Suite = 25, -- à la fin d'une partie, sans attendre un vote
	Presse = 3, -- tout le monde a voté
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

-- Ce qu'envoie un joueur ; nil : ce n'est pas un vote.
function Vote.valider(mode: any, carte: any, robots: any): Voix?
	if table.find(Vote.Modes, mode) and table.find(Vote.Cartes, carte) and table.find(Vote.Robots, robots) then
		return { Mode = mode, Carte = carte, Robots = robots }
	end
	return nil
end

function Vote.ecrire(v: Voix): string
	return `{v.Mode}/{v.Carte}/{v.Robots}`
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

-- Le choix qui a le plus de voix dans chaque liste ; à égalité, un de ceux-là au hasard.
function Vote.depouiller(voix: { Voix }, tirer: (number) -> number): Voix
	local n = Vote.compter(voix)
	local function gagnant(quoi: string, choix: { any }): any
		local premiers, record = {}, 0
		for _, x in choix do
			local v = n[`{quoi}_{x}`] or 0
			if v > record then
				premiers, record = { x }, v
			elseif v == record and v > 0 then
				table.insert(premiers, x)
			end
		end
		return if #premiers > 0 then premiers[tirer(#premiers)] else choix[1]
	end
	return { Mode = gagnant("Mode", Vote.Modes), Carte = gagnant("Carte", Vote.Cartes), Robots = gagnant("Robots", Vote.Robots) }
end

return Vote
