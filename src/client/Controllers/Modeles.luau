--!strict
-- Les modèles 3D envoyés par le serveur (ModeleService) : là ou pas, et téléchargés ou pas. Une pièce peut exister sans que sa forme et sa
-- peinture soient arrivées : on ne verrait que du vide. Personne d'autre n'attend un modèle avec WaitForChild : un seul qui manque
-- bloquerait chaque robot et chaque décor, l'un après l'autre.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modeles = {}

local OUVRIERS = 8 -- téléchargements en même temps
Modeles.Peintures = "Peintures" -- les peintures claires et polies des robots, à part des modèles

type Colis = { Total: number, Fait: number }
type Envoi = { Quoi: Instance, Colis: Colis }
local entiers: { [string]: Instance } = {}
local limites: { [string]: number } = {} -- jusqu'à quand on attend ce modèle, pour toutes les demandes ensemble
local patiences: { [string]: number } = {} -- pareil, pour son contenu
local colis: { [string]: Colis } = {}
local file: { Envoi } = {}
local ouvriers = 0

-- Toutes ses pièces et leurs peintures sont là.
local function entier(source: Instance): boolean
	local enfants = source:GetChildren()
	if #enfants == 0 or #enfants < ((source:GetAttribute("Pieces") or 0) :: number) then
		return false
	end
	for _, piece in enfants do
		if piece:GetAttribute("Texturee") and not piece:FindFirstChild("Surface") then
			return false
		end
	end
	return true
end

-- Ce modèle, arrivé en entier ; nil : pas encore. N'attend jamais.
function Modeles.la(nom: string): Instance?
	if entiers[nom] then
		return entiers[nom]
	end
	local dossier = ReplicatedStorage:FindFirstChild("ModelesRobots")
	local source = if dossier then dossier:FindFirstChild(nom) else nil
	if source and entier(source) then
		entiers[nom] = source
		return source
	end
	return nil
end

-- Le serveur n'a pas pu le charger. Il essaie encore : le modèle peut arriver plus tard (`guetter`).
function Modeles.absent(nom: string): boolean
	local dossier = ReplicatedStorage:FindFirstChild("ModelesRobots")
	return dossier ~= nil and dossier:GetAttribute(nom) == "Absent"
end

-- On ne l'attend plus : le serveur ne l'a pas, ou il a trop tardé.
function Modeles.perdu(nom: string): boolean
	return not Modeles.la(nom) and (Modeles.absent(nom) or os.clock() > (limites[nom] or math.huge))
end

-- Attend ce modèle ; nil : on fait sans. Au plus `attente` secondes en tout depuis la première demande : la suivante n'attend pas de nouveau.
function Modeles.attendre(nom: string, attente: number): Instance?
	limites[nom] = limites[nom] or os.clock() + attente
	local source = Modeles.la(nom)
	while not source and os.clock() < limites[nom] and not Modeles.absent(nom) do
		task.wait()
		source = Modeles.la(nom)
	end
	return source
end

-- Pareil pour plusieurs à la fois : `attente` secondes au plus pour l'ensemble. Ceux qui manquent, on fait sans.
function Modeles.attendreTous(noms: { string }, attente: number)
	for _, nom in noms do
		limites[nom] = limites[nom] or os.clock() + attente
	end
	for _, nom in noms do
		Modeles.attendre(nom, attente)
	end
end

-- Appelle `faire` quand ce modèle, qui manquait, est enfin là. Rien s'il y est déjà.
function Modeles.guetter(nom: string, faire: () -> ())
	if not Modeles.la(nom) then
		task.spawn(function()
			while not Modeles.la(nom) do
				task.wait(0.5)
			end
			faire()
		end)
	end
end

-- Appelle `faire` tout de suite si ce modèle est là, sinon dès qu'il arrive.
function Modeles.quand(nom: string, faire: () -> ())
	if Modeles.la(nom) then
		faire()
	else
		Modeles.guetter(nom, faire)
	end
end

-- ---- Télécharger d'avance

local function travailler()
	while file[1] do
		local x = table.remove(file, 1) :: Envoi
		pcall(function()
			ContentProvider:PreloadAsync({ x.Quoi })
		end)
		x.Colis.Fait += 1
	end
	ouvriers -= 1
end

-- Télécharge les formes et les peintures de ce modèle, une seule fois ; n'attend pas. `presse` : avant tout ce qui attend déjà.
function Modeles.telecharger(nom: string, presse: boolean?)
	local c = colis[nom]
	if not c then
		local source = if nom == Modeles.Peintures then ReplicatedStorage:FindFirstChild(nom) else Modeles.la(nom)
		if not source then
			return
		end
		local neuf: Colis = { Total = 0, Fait = 0 }
		colis[nom], c = neuf, neuf
		-- Chaque peinture sert à beaucoup de pièces : une seule fois, et la première.
		local vues: { [any]: boolean } = {}
		local liste: { Instance } = {}
		for _, piece in source:GetChildren() do
			local peinture = piece:GetAttribute("Peinture")
			local surface = piece:FindFirstChild("Surface")
			if surface and peinture and not vues[peinture] then
				vues[peinture] = true
				table.insert(liste, 1, surface)
			end
			table.insert(liste, piece)
		end
		for i, x in liste do
			neuf.Total += 1
			local envoi = { Quoi = x, Colis = neuf }
			if presse then
				table.insert(file, i, envoi)
			else
				table.insert(file, envoi)
			end
		end
	elseif presse and c.Fait < c.Total then
		local devant, derriere: { Envoi } = {}, {}
		for _, x in file do
			table.insert(if x.Colis == c then devant else derriere, x)
		end
		table.move(derriere, 1, #derriere, #devant + 1, devant)
		file = devant
	end
	while ouvriers < OUVRIERS and file[1] do
		ouvriers += 1
		task.spawn(travailler)
	end
end

-- Part de ce modèle déjà téléchargée, de 0 (il n'est même pas arrivé) à 1.
function Modeles.part(nom: string): number
	local c = colis[nom]
	return if not c then 0 elseif c.Total == 0 then 1 else c.Fait / c.Total
end

-- Attend que tout ça soit téléchargé, `attente` secondes au plus chacun depuis la première demande. Un modèle qui n'existe pas ne fait pas attendre.
function Modeles.patienter(noms: { string }, attente: number)
	for _, nom in noms do
		Modeles.telecharger(nom, true)
		patiences[nom] = patiences[nom] or os.clock() + attente
		while colis[nom] and Modeles.part(nom) < 1 and os.clock() < patiences[nom] do
			task.wait()
		end
	end
end

return Modeles
