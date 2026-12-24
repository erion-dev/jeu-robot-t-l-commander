--!strict
-- Le vote du serveur, côté joueur : lit la fiche ReplicatedStorage.Scrutin (voir VoteService) pour le menu, et montre en haut de l'écran une
-- annonce quand un vote est lancé ou qu'une partie se joue sans nous. Voter ou rejoindre : jamais obligé.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modes = require(ReplicatedStorage.Shared.Modes)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PartieController = require(script.Parent.PartieController)
local PartieVue = require(script.Parent.PartieVue)
local PreferencesController = require(script.Parent.PreferencesController)

local VoteController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local CADENCE = 0.25 -- secondes entre deux lectures de la fiche

export type Lecture = {
	Etat: "Vote" | "Partie",
	Reste: number?, -- secondes avant que le vote se ferme ; nil : personne n'a encore voté
	Votants: number,
	Mode: Modes.Mode?, -- de la partie en cours
	Carte: string?,
	Robots: number,
}

local joueur = Players.LocalPlayer
local scrutin: Configuration?
local annonce: ImageLabel
local titre: TextLabel
local sous: TextLabel
local icone: ImageLabel
local bouton: Habillage.Bouton
local suiveurs: { () -> () } = {}
local ouvrir = function() end -- le menu
local cachee = false

function VoteController.lire(): Lecture
	local f = scrutin
	local a: any = if f then f:GetAttributes() else {}
	return {
		Etat = a.Etat or "Vote",
		Reste = if a.Fin then math.max(a.Fin - workspace:GetServerTimeNow(), 0) else nil,
		Votants = a.Votants or 0,
		Mode = Modes.ParCle[a.Mode or ""],
		Carte = a.Carte,
		Robots = a.Robots or 0,
	}
end

-- Combien de joueurs veulent ce choix : ("Mode", "Duel"), ("Carte", "Arene"), ("Robots", 0).
function VoteController.voix(quoi: string, choix: any): number
	return if scrutin then (scrutin:GetAttribute(`{quoi}_{choix}`) or 0) :: number else 0
end

local function demander(...: any)
	local evenement = ReplicatedStorage:FindFirstChild("Vote") :: RemoteEvent?
	if evenement then
		evenement:FireServer(...)
	end
end

function VoteController.voter(mode: string, carte: string, robots: number)
	demander("Voter", mode, carte, robots)
end

function VoteController.rejoindre()
	local carte = VoteController.lire().Carte
	if carte then
		DecorController.preparer(carte)
		demander("Rejoindre")
	end
end

-- Aller dans une arène sans partie.
function VoteController.libre(carte: string)
	DecorController.preparer(carte)
	demander("Libre", carte)
end

function VoteController.surChangement(faire: () -> ())
	table.insert(suiveurs, faire)
end

function VoteController.surOuvrir(faire: () -> ())
	ouvrir = faire
end

-- « commence dans 8 s », « 3 joueurs »...
function VoteController.avancee(carte: string): string
	local f = PartieController.fiche(carte)
	if not f then
		return ""
	end
	local joueurs = 0
	for _, j in Players:GetPlayers() do
		joueurs += if j:GetAttribute("Carte") == carte then 1 else 0
	end
	local combien = if joueurs == 0 then "personne pour l'instant" elseif joueurs == 1 then "1 joueur" else `{joueurs} joueurs`
	if f:GetAttribute("Etat") ~= "Attente" then
		return `en cours · {combien}`
	end
	local reste = ((f:GetAttribute("Fin") or 0) :: number) - workspace:GetServerTimeNow()
	return if reste > 0 then `dans {math.ceil(reste)} s · {combien}` else combien
end

local function dessiner()
	local x = VoteController.lire()
	local ici = DecorController.carte().Nom
	local montre = false
	if x.Etat == "Partie" and x.Mode and x.Carte and x.Carte ~= ici then
		montre = true
		titre.Text, sous.Text = PartieVue.majuscules(x.Mode.Nom), VoteController.avancee(x.Carte)
		bouton.Texte.Text = "REJOINDRE"
		bouton.Peindre(C.Accent)
		Habillage.dessiner(icone, x.Mode.Cle)
	elseif x.Etat == "Vote" and x.Reste and not PartieController.encours() then
		montre = true
		local vote = joueur:GetAttribute("Vote") ~= nil
		titre.Text = `VOTE : {math.ceil(x.Reste)} s`
		sous.Text = if x.Votants == 0 then "le prochain combat" elseif x.Votants == 1 then "1 vote" else `{x.Votants} votes`
		bouton.Texte.Text = if vote then "CHANGER" else "VOTER"
		bouton.Peindre(if vote then C.Sombre else C.Accent)
		Habillage.dessiner(icone, "Choisi")
	end
	annonce.Visible = montre and not cachee
end

-- Le menu ouvert dit déjà tout.
function VoteController.cacher(oui: boolean)
	cachee = oui
	dessiner()
end

function VoteController.interface(parent: Instance)
	local gui = Habillage.ecran("Vote", 3)
	annonce = Habillage.plaque(gui, "Plaque", UDim2.new(0.5, 0, 0, 50), UDim2.fromOffset(350, 52))
	annonce.Name = "Annonce"
	annonce.AnchorPoint = Vector2.new(0.5, 0)
	annonce.Visible = false
	icone = Habillage.icone(annonce, "Choisi", UDim2.fromOffset(32, 25), 32, C.Accent)
	titre = Habillage.texte(annonce, "", 19, P.Choc, UDim2.fromOffset(56, 6), UDim2.fromOffset(160, 22))
	titre.Name = "Titre"
	Habillage.ajuster(titre, 19)
	sous = Habillage.texte(annonce, "", 16, P.Gras, UDim2.fromOffset(56, 27), UDim2.fromOffset(160, 18), C.Pale)
	sous.Name = "Sous"
	Habillage.ajuster(sous, 16)
	bouton = Habillage.bouton(annonce, "Agir", " ", UDim2.fromOffset(222, 7), UDim2.fromOffset(118, 36), C.Accent)
	Habillage.ajuster(bouton.Texte, 18)
	bouton.Objet.Selectable = false -- à la manette : la touche du menu, qui propose la même chose
	bouton.Objet.Activated:Connect(function()
		if VoteController.lire().Etat == "Partie" then
			VoteController.rejoindre()
		else
			ouvrir()
		end
	end)
	local echelle = Instance.new("UIScale")
	echelle.Parent = annonce
	local function ajuster()
		echelle.Scale = math.max(Habillage.scores(gui.AbsoluteSize + Vector2.new(0, 36)), 0.8)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	gui.Parent = parent
	ajuster()
end

function VoteController.demarrer()
	VoteController.interface(joueur:WaitForChild("PlayerGui"))
	task.spawn(function()
		local f = ReplicatedStorage:WaitForChild("Scrutin") :: Configuration
		scrutin = f
		f:GetAttributeChangedSignal("Etat"):Connect(function()
			local carte = VoteController.lire().Carte
			if carte then
				DecorController.preparer(carte) -- qui la rejoint n'attend pas son décor
			end
		end)
		while true do
			dessiner()
			for _, faire in suiveurs do
				faire()
			end
			task.wait(CADENCE)
		end
	end)
	PreferencesController.surChangement(dessiner)
end

return VoteController
