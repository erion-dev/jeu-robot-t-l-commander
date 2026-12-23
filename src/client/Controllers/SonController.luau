--!strict
-- Joue les sons de `Sons` sur cet écran : couches jouées ensemble, une prise différente à chaque fois, coupe en fondu, nombre de voix limité.
-- Dans un objet du monde, le son vient de là ; ailleurs (dossier, écran), on l'entend partout pareil. Tout passe par le groupe des réglages.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local PreferencesController = require(script.Parent.PreferencesController)
local Sons = require(ReplicatedStorage.Shared.Sons)

local SonController = {}

local LEGER = UserInputService.TouchEnabled and not UserInputService.MouseEnabled -- téléphone : moins de voix et de prises
local MAX = if LEGER then 18 else 36 -- voix en même temps, toutes sortes confondues
local PRES = 18 -- la caméra est toujours à une quinzaine de studs : en dessous, plein volume
local LOIN = 220
local FONDU = 0.18
local LONG = 9 -- aucun bruit bref ne dure plus

export type Boucle = { { Son: Sound, Force: number } }

local vivantes = 0
local voix: { [string]: number } = {}
local dernieres: { [any]: number } = {}

-- Combien de prises de ce bruit on garde ici.
local function prises(couche: Sons.Couche): number
	return if LEGER then math.min(#couche.Ids, 2) else #couche.Ids
end

local function tirer(couche: Sons.Couche): number
	local n = prises(couche)
	local i = math.random(n)
	if n > 1 and i == dernieres[couche] then
		i = i % n + 1
	end
	dernieres[couche] = i
	return couche.Ids[i]
end

local function creer(id: number, loin: number, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = `rbxassetid://{id}`
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = PRES
	s.RollOffMaxDistance = loin
	s.SoundGroup = PreferencesController.sons()
	s.Parent = parent
	return s
end

local function jouerCouche(nom: string, couche: Sons.Couche, parent: Instance, loin: number, hauteur: number, force: number)
	local s = creer(tirer(couche), loin, parent)
	local entre = couche.Haut or { 0.96, 1.05 }
	s.PlaybackSpeed = (entre[1] + math.random() * (entre[2] - entre[1])) * hauteur
	s.Volume = couche.Force * force * (0.9 + math.random() * 0.2)
	vivantes += 1
	voix[nom] = (voix[nom] or 0) + 1
	s.Destroying:Once(function()
		vivantes -= 1
		voix[nom] -= 1
	end)
	s.Ended:Once(function()
		s:Destroy()
	end)
	local fin = couche.Fin or LONG
	task.delay(fin - FONDU, function()
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(FONDU), { Volume = 0 }):Play()
		end
	end)
	task.delay(fin, s.Destroy, s)
	s:Play()
end

-- `hauteur` : plus aigu au-dessus de 1. `force` : part du volume.
function SonController.jouer(nom: string, parent: Instance, hauteur: number?, force: number?)
	local son = Sons[nom]
	local couches = son.Couches
	local loin = son.Loin or LOIN
	if (voix[nom] or 0) >= (son.Voix or 4) * #couches then
		return
	end
	local ou = parent
	if parent:IsA("BasePart") then
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - parent.Position).Magnitude > loin then
			return
		end
		if parent.Name == "Effet" and not son.Suit then
			-- L'effet disparaît avant la fin du bruit : le son a son propre point.
			local point = Instance.new("Attachment")
			point.Name = "Son"
			point.Parent = workspace.Terrain
			point.WorldPosition = parent.Position
			task.delay(LONG + 1, point.Destroy, point)
			ou = point
		end
	end
	for n, couche in couches do
		if vivantes >= MAX and n > 1 then
			return -- trop de bruit : seulement la couche principale
		end
		if couche.Retard then
			task.delay(couche.Retard, function()
				if ou.Parent then
					jouerCouche(nom, couche, ou, loin, hauteur or 1, force or 1)
				end
			end)
		else
			jouerCouche(nom, couche, ou, loin, hauteur or 1, force or 1)
		end
	end
end

-- Son en boucle, muet au départ : `doser` règle son volume.
function SonController.boucle(nom: string, parent: Instance): Boucle
	local boucle: Boucle = {}
	for _, couche in Sons[nom].Couches do
		local s = creer(couche.Ids[1], Sons[nom].Loin or LOIN, parent)
		s.Name = nom
		s.Looped = true
		s.Volume = 0
		table.insert(boucle, { Son = s, Force = couche.Force })
	end
	return boucle
end

-- `part` : volume voulu, de 0 à 1. `vite` : part du chemin faite cette fois. Muet, il ne tourne pas.
function SonController.doser(boucle: Boucle, part: number, vite: number?)
	for _, x in boucle do
		local s = x.Son
		s.Volume += (x.Force * part - s.Volume) * (vite or 1)
		local joue = part > 0 or s.Volume > 0.01
		if joue ~= s.Playing then
			s.Playing = joue
		end
	end
end

-- Charge ces sons (tous les bruits brefs du combat si on ne dit rien). Attend la fin.
function SonController.charger(noms: { string }?)
	local liste: { Instance } = {}
	local dossier = Instance.new("Folder")
	dossier.Name = "SonsPrets"
	dossier.Parent = SoundService
	for nom, son in Sons do
		if if noms then table.find(noms, nom) ~= nil else not son.Boucle and not nom:match("^Film") then
			for _, couche in son.Couches do
				for i = 1, if son.Boucle then 1 else prises(couche) do
					local s = Instance.new("Sound")
					s.SoundId = `rbxassetid://{couche.Ids[i]}`
					s.Volume = 0
					s.Parent = dossier
					table.insert(liste, s)
				end
			end
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, liste)
end

function SonController.demarrer()
	-- Dix chocs en même temps ne saturent pas : tout ce qui dépasse est tassé.
	local tasse = Instance.new("CompressorSoundEffect")
	tasse.Threshold = -14
	tasse.Ratio = 5
	tasse.Attack = 0.006
	tasse.Release = 0.16
	tasse.GainMakeup = 0
	tasse.Parent = PreferencesController.sons()
	task.delay(5, SonController.charger, nil) -- la cinématique charge d'abord les siens
end

return SonController
