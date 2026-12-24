--!strict
-- Charge les robots, les armes, le décor et la télécommande 3D envoyés sur Roblox (ids dans Shared/Assets), remet chaque pièce dans le repère
-- de son segment et range le résultat dans ReplicatedStorage.ModelesRobots pour tous les écrans.

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Shared = ReplicatedStorage.Shared
local Assets = require(Shared.Assets)
local Assemblage = require(Shared.Robots.Assemblage)
local Arachnide = require(Shared.Robots.Arachnide)
local ArachnideFiche = require(Shared.Robots.ArachnideFiche)
local Armes = require(Shared.Robots.Armes)
local ArmesFiche = require(Shared.Robots.ArmesFiche)
local DecorFiche = require(Shared.Cartes.DecorFiche)
local AbysseFiche = require(Shared.Cartes.AbysseFiche)
local BanquiseFiche = require(Shared.Cartes.BanquiseFiche)
local ForgeFiche = require(Shared.Cartes.ForgeFiche)
local GareFiche = require(Shared.Cartes.GareFiche)
local BossFiche = require(Shared.Robots.BossFiche)
local ChassisFiche = require(Shared.Robots.ChassisFiche)
local ModifsFiche = require(Shared.Robots.ModifsFiche)
local TelecommandeFiche = require(Shared.Film.TelecommandeFiche)

local ModeleService = {}

local ESSAIS = 3

local function telecharger(nom: string, id: number): Instance?
	for essai = 1, ESSAIS do
		local ok, resultat = pcall(InsertService.LoadAsset, InsertService, id)
		if ok then
			return resultat
		end
		warn(`[ModeleService] {nom} ({id}), essai {essai} : {resultat}`)
		task.wait(essai * 2)
	end
	return nil
end

local function habiller(piece: MeshPart, nom: string, couleurs: any)
	if nom:match("Lumiere$") then
		piece.Color = couleurs.Accent
		piece.Material = Enum.Material.Neon
	elseif nom:match("Coque$") then
		piece.Color = couleurs.Coque
		piece.Material = Enum.Material.SmoothPlastic
		piece.Reflectance = 0.04
	else
		piece.Color = couleurs.Noyau
		piece.Material = Enum.Material.Metal
	end
end

local function preparer(nom: string, contenu: Instance, fiche: any, couleurs: any): Folder?
	local importees = {}
	for _, d in contenu:GetDescendants() do
		if d:IsA("MeshPart") then
			importees[d.Name] = d
		end
	end
	local ok, pieces, erreur = pcall(Assemblage.normaliser, fiche.Pieces, importees :: any)
	if not ok then
		warn(`[ModeleService] {nom} : {pieces}`)
		return nil
	end
	if erreur > 0.2 then
		warn(`[ModeleService] {nom} : le modèle importé ne correspond pas à sa fiche (écart {erreur} studs)`)
	end
	local dossier = Instance.new("Folder")
	dossier.Name = nom
	for _, fichePiece in fiche.Pieces do
		local piece = importees[fichePiece.Nom] :: MeshPart
		piece:ClearAllChildren()
		piece.Anchored = true
		piece.CanCollide = false
		piece.CanTouch = false
		piece.CanQuery = false
		local taille, place = pieces[fichePiece.Nom].Size, pieces[fichePiece.Nom].CFrame
		if fichePiece.Segment == "Tete" then
			taille *= Arachnide.EchelleTete
			place = place.Rotation + Arachnide.ReduireTete(place.Position)
		elseif fichePiece.Segment:match("^Pince") then
			taille *= Arachnide.EchellePince
			place = place.Rotation + place.Position * Arachnide.EchellePince
		end
		piece.Size = taille
		piece.CFrame = place
		-- Position de la pièce dans son segment, lue par l'animation de chaque écran.
		piece:SetAttribute("Place", place)
		piece:SetAttribute("Segment", fichePiece.Segment)
		habiller(piece, fichePiece.Nom, couleurs)
		-- Peinture et relief : un jeu pour les pattes, un pour le reste du robot, un pour tout le reste.
		local arme = Armes.Liste[fichePiece.Segment]
		if arme and piece.Material == Enum.Material.Neon then
			piece.Color = arme.Couleur
		end
		local jeu = if arme or nom == "Decor" or nom == "Forge" or nom == "Abysse" or nom == "Banquise" or nom == "Gare" or nom == "Telecommande" or nom == "Modifs" or nom == "Boss" or nom == "Chassis" then "Tout" elseif fichePiece.Segment:match("[DG]$") then "Pattes" else "Tronc"
		local surface = (ServerStorage :: any).Surfaces:FindFirstChild(`{nom}_{jeu}`)
		local verre = fichePiece.Segment == "Vitre" and fichePiece.Nom ~= "Vitre_Corps" -- sans peinture : RobotPieces lui donne sa matière
		if surface and piece.Material ~= Enum.Material.Neon and not verre then
			piece.Reflectance = 0
			local copie = surface:Clone()
			copie.Name = "Surface"
			copie.Parent = piece
			piece:SetAttribute("Texturee", true)
			piece:SetAttribute("Peinture", `{nom}_{jeu}`) -- ses versions claire (_Nue) et polie (_Chrome), pour les autres couleurs
		end
		piece.Parent = dossier
	end
	return dossier
end

function ModeleService.charger()
	local dossier = Instance.new("Folder")
	dossier.Name = "ModelesRobots"
	dossier.Parent = ReplicatedStorage
	local peintures = Instance.new("Folder")
	peintures.Name = "Peintures"
	for _, surface in (ServerStorage :: any).Surfaces:GetChildren() do
		if surface.Name:match("_Nue$") or surface.Name:match("_Chrome$") then
			surface:Clone().Parent = peintures
		end
	end
	peintures.Parent = ReplicatedStorage
	for nom, fiche in { Arachnide = ArachnideFiche, Armes = ArmesFiche, Decor = DecorFiche, Forge = ForgeFiche, Abysse = AbysseFiche, Banquise = BanquiseFiche, Gare = GareFiche, Telecommande = TelecommandeFiche, Modifs = ModifsFiche, Boss = BossFiche, Chassis = ChassisFiche } :: { [string]: any } do
		task.spawn(function()
			local contenu = telecharger(nom, (Assets.Modeles :: any)[nom])
			if not contenu then
				warn(`[ModeleService] {nom} restera invisible : modèle introuvable`)
				return
			end
			local modele = preparer(nom, contenu, fiche, Arachnide.Couleurs)
			if modele then
				modele.Parent = dossier
			end
			contenu:Destroy()
		end)
	end
end

return ModeleService
