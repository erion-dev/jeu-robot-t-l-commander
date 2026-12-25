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
local LuneFiche = require(Shared.Cartes.LuneFiche)
local TempeteFiche = require(Shared.Cartes.TempeteFiche)
local UsineFiche = require(Shared.Cartes.UsineFiche)
local BossFiche = require(Shared.Robots.BossFiche)
local ChassisFiche = require(Shared.Robots.ChassisFiche)
local ModifsFiche = require(Shared.Robots.ModifsFiche)
local TelecommandeFiche = require(Shared.Film.TelecommandeFiche)

local ModeleService = {}

local ESSAIS = 3 -- avant de dire aux écrans de faire sans
local DOUTE = 20 -- secondes entre deux essais ensuite

-- Dans l'ordre où l'on en a besoin : le hangar et les robots d'abord.
local ORDRE = { "Arachnide", "Decor", "Chassis", "Modifs", "Telecommande", "Armes", "Forge", "Abysse", "Banquise", "Gare", "Usine", "Tempete", "Lune", "Boss" }
local FICHES: { [string]: any } = {
	Arachnide = ArachnideFiche, Armes = ArmesFiche, Decor = DecorFiche, Forge = ForgeFiche, Abysse = AbysseFiche, Banquise = BanquiseFiche,
	Gare = GareFiche, Usine = UsineFiche, Tempete = TempeteFiche, Lune = LuneFiche, Telecommande = TelecommandeFiche, Modifs = ModifsFiche, Boss = BossFiche, Chassis = ChassisFiche,
}

local function telecharger(nom: string, id: number): Instance?
	local ok, resultat = pcall(InsertService.LoadAsset, InsertService, id)
	if not ok then
		warn(`[ModeleService] {nom} ({id}) : {resultat}`)
	end
	return if ok then resultat else nil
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
	local parts: { MeshPart } = {}
	local vues = {}
	for _, d in contenu:GetDescendants() do
		if d:IsA("MeshPart") then
			table.insert(parts, d)
			table.insert(vues, { Nom = d.Name, CFrame = d.CFrame, Size = d.Size })
		end
	end
	-- Une pièce mal nommée est retrouvée par sa place ; une pièce introuvable manque, mais les autres se montrent.
	local importees: { [string]: MeshPart } = {}
	local presentes = {}
	local numeros = Assemblage.apparier(fiche.Pieces, vues)
	for _, fichePiece in fiche.Pieces do
		local i = numeros[fichePiece.Nom]
		if i then
			importees[fichePiece.Nom] = parts[i]
			table.insert(presentes, fichePiece)
			if parts[i].Name ~= fichePiece.Nom then
				warn(`[ModeleService] {nom} : {fichePiece.Nom} s'appelait {parts[i].Name}`)
				parts[i].Name = fichePiece.Nom
			end
		else
			warn(`[ModeleService] {nom} : {fichePiece.Nom} est introuvable`)
		end
	end
	if #presentes < 3 then
		return nil
	end
	local ok, pieces, erreur = pcall(Assemblage.normaliser, presentes, importees :: any)
	if not ok then
		warn(`[ModeleService] {nom} : {pieces}`)
		return nil
	end
	if erreur > 0.2 then
		warn(`[ModeleService] {nom} : le modèle importé ne correspond pas à sa fiche (écart {erreur} studs)`)
	end
	local dossier = Instance.new("Folder")
	dossier.Name = nom
	dossier:SetAttribute("Pieces", #presentes) -- les écrans savent quand tout est arrivé
	for _, fichePiece in presentes do
		local piece = importees[fichePiece.Nom]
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
		local jeu = if fichePiece.Jeu then fichePiece.Jeu elseif arme or nom == "Decor" or nom == "Forge" or nom == "Abysse" or nom == "Banquise" or nom == "Gare" or nom == "Usine" or nom == "Tempete" or nom == "Lune" or nom == "Telecommande" or nom == "Modifs" or nom == "Boss" or nom == "Chassis" then "Tout" elseif fichePiece.Segment:match("[DG]$") then "Pattes" else "Tronc"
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
	for _, nom in ORDRE do
		task.spawn(function()
			local essai = 0
			while true do
				essai += 1
				local contenu = telecharger(nom, (Assets.Modeles :: any)[nom])
				local modele = if contenu then preparer(nom, contenu, FICHES[nom], Arachnide.Couleurs) else nil
				if contenu then
					contenu:Destroy()
				end
				if modele then
					dossier:SetAttribute(nom, nil)
					modele.Parent = dossier
					return
				end
				if essai == ESSAIS then
					dossier:SetAttribute(nom, "Absent") -- personne ne l'attend plus ; s'il arrive, il se montrera
				end
				task.wait(if essai < ESSAIS then essai else DOUTE)
			end
		end)
	end
end

return ModeleService
