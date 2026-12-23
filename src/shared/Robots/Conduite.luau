--!strict
-- Fait avancer la racine d'un robot : même code pour un joueur (sur son écran) et pour l'IA (serveur).

local Reglages = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)
local Equilibre = require(script.Parent.Equilibre)
local Obstacle = require(script.Parent.Obstacle)
local Turbo = require(script.Parent.Turbo)

export type Conduite = { Vitesse: Vector3, Lacet: number, Rotation: number, Turbo: Turbo.Etat }

local Conduite = {}

local PRISE = 0.45 -- allure pendant qu'une pince tient une patte
local TOMBE = 0.2 -- allure maximum pendant une chute : il rampe
local ESPACE = 9.5 -- distance gardée entre deux robots : leurs pattes ne se mélangent pas
local ESPACE_ELAN = 7.5 -- pendant un élan : il vient percuter
local ECARTE = 5 -- studs par seconde, au plus, pour s'écarter
local BOITE = Reglages.Racine.Taille - Vector3.new(0.6, 0.6, 0.6) -- ce qu'on glisse devant lui pour voir s'il passe
local PLACE_ELAN = 2 -- studs libres qu'il faut pour s'élancer
local BAISSE = 1.7 -- à terre, la racine descend d'autant
local COINS =
	{ Vector3.zero, Vector3.new(2.6, 0, 2.6), Vector3.new(-2.6, 0, 2.6), Vector3.new(2.6, 0, -2.6), Vector3.new(-2.6, 0, -2.6) }

function Conduite.nouvelle(racine: BasePart): Conduite
	local _, y = racine.CFrame:ToOrientation()
	return { Vitesse = Vector3.zero, Lacet = y, Rotation = 0, Turbo = Turbo.nouveau() }
end

-- Hauteur moyenne du sol sous le robot ; nil s'il n'y a rien dessous.
local function hauteurSol(cf: CFrame, rayon: RaycastParams): number?
	local somme, n = 0, 0
	for _, d in COINS do
		local touche = workspace:Raycast(cf * d, Vector3.new(0, -30, 0), rayon)
		if touche then
			somme += touche.Position.Y
			n += 1
		end
	end
	return if n > 0 then somme / n else nil
end

-- Coup reçu : le robot est repoussé, puis freine tout seul.
function Conduite.pousser(c: Conduite, poussee: Vector3)
	c.Vitesse += poussee
end

-- Peut-il sauter ou s'élancer ? Pas en tombant, tenu, sonné, en garde ou sans aucune patte.
-- Celui qui tient une patte peut s'élancer (`elan`) : c'est ainsi qu'il l'arrache d'un coup.
local function libre(modele: Instance, elan: boolean?): boolean
	return not (
		modele:GetAttribute("Detruit")
		or modele:GetAttribute("Chute")
		or (modele:GetAttribute("Prise") and not (elan and modele:GetAttribute("Tient")))
		or modele:GetAttribute("Bloque")
		or modele:GetAttribute("Etourdi")
	) and Equilibre.etat(modele:GetAttribute("Pattes") :: string?).Restantes > 0
end

-- Trop près d'un autre robot : la vitesse vers lui s'annule et il s'écarte en douceur, sans rester bloqué.
local function ecarter(modele: Instance, r: BasePart, vitesse: Vector3, espace: number): Vector3
	for _, autre in (modele.Parent :: Instance):GetChildren() do
		local racine = if autre:IsA("Model") then autre.PrimaryPart else nil
		if autre ~= modele and racine and not autre:GetAttribute("Detruit") then
			local vers = racine.Position - r.Position
			local plat = Vector3.new(vers.X, 0, vers.Z)
			local distance = plat.Magnitude
			if math.abs(vers.Y) < 2.5 and distance < espace and distance > 0.1 then
				local n = plat / distance
				local eloigne = -vitesse:Dot(n)
				local voulu = math.min(ECARTE, (espace - distance) * 2.5)
				if eloigne < voulu then
					vitesse -= n * (voulu - eloigne)
				end
			end
		end
	end
	return vitesse
end

function Conduite.sauter(c: Conduite, r: BasePart): boolean
	return r.Parent ~= nil and libre(r.Parent) and Turbo.sauter(c.Turbo)
end

-- Élan : tout droit, à vitesse constante, et il s'arrête net contre un mur. Collé à un mur, il ne part pas.
function Conduite.dash(c: Conduite, r: BasePart, vers: Vector3, rayon: RaycastParams): boolean
	if r.Parent == nil or vers.Magnitude < 0.1 or not libre(r.Parent, true) then
		return false
	end
	local place = Obstacle.libre(r.CFrame, BOITE, vers.Unit, PLACE_ELAN, rayon)
	return place >= PLACE_ELAN and Turbo.dash(c.Turbo, vers.Unit)
end

-- `voulu` : direction dans le monde, longueur 0 à 1. `turbo` : saut maintenu, pour voler. `rayon` : voir Obstacle.filtre.
function Conduite.avancer(c: Conduite, r: BasePart, voulu: Vector3, dt: number, rayon: RaycastParams, turbo: boolean?)
	local modele = r.Parent
	local moteur = r:FindFirstChild("Moteur") :: LinearVelocity?
	local cap = r:FindFirstChild("Cap") :: AlignOrientation?
	if not (modele and moteur and cap) or modele:GetAttribute("Detruit") then
		return
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	local chute = modele:GetAttribute("Chute") == true

	local allure = etat.Allure * (if modele:GetAttribute("Prise") then PRISE else 1)
	if modele:GetAttribute("Bloque") then
		allure *= Combat.AllureGarde
	end
	if chute then
		allure = math.min(allure, TOMBE)
	end
	if modele:GetAttribute("Etourdi") then
		allure, voulu = 0, Vector3.zero -- bouclier brisé : il ne peut plus rien faire
	end

	local sol = hauteurSol(r.CFrame, rayon)
	local haut = if sol then r.Position.Y - sol - Reglages.Racine.Hauteur else 30
	local montee, coince = Turbo.avancer(c.Turbo, dt, turbo == true and libre(modele), haut, r.AssemblyLinearVelocity.Y)
	if montee and not modele:GetAttribute("Prise") then
		allure = math.max(allure, 0.7) * 1.15 -- en l'air, les pattes ne comptent plus
	end

	-- Un robot bancal est tiré du côté où il lui manque des pattes : il faut corriger sa route.
	local tire = CFrame.Angles(0, c.Lacet, 0):VectorToWorldSpace(etat.Penche) * 1.6 * voulu.Magnitude
	local but3 = (voulu + tire) * Reglages.Vitesse * allure
	if but3.Magnitude > Reglages.Vitesse * allure then
		but3 = but3.Unit * Reglages.Vitesse * allure
	end
	local ecart = but3 - c.Vitesse
	local pas = Reglages.Acceleration * dt
	c.Vitesse = if ecart.Magnitude > pas then c.Vitesse + ecart.Unit * pas else but3
	if c.Turbo.Dash > 0 then
		c.Vitesse = c.Turbo.Vers * Turbo.VitesseDash
	elseif c.Vitesse.Magnitude > Turbo.VitesseDash * 0.7 then
		c.Vitesse *= math.exp(-9 * dt) -- fin d'élan : il freine fort
	end
	if coince then
		c.Vitesse += CFrame.Angles(0, c.Lacet, 0).LookVector * 16 -- posé sur un robot : il glisse à côté
	end

	if not montee and not modele:GetAttribute("Prise") then
		c.Vitesse = ecarter(modele, r, c.Vitesse, if c.Turbo.Dash > 0 then ESPACE_ELAN else ESPACE)
	end

	-- Jamais dans un mur, quelle que soit la vitesse.
	local gene
	c.Vitesse, gene = Obstacle.glisser(r.CFrame, BOITE, c.Vitesse, dt, rayon)
	if gene and c.Turbo.Dash > 0 then
		c.Turbo.Dash = 0
		if c.Vitesse.Magnitude > Reglages.Vitesse then
			c.Vitesse = c.Vitesse.Unit * Reglages.Vitesse
		end
	end

	-- Le robot marche tout de suite dans la bonne direction et se tourne en chemin.
	local but = 0
	if voulu.Magnitude > 0.05 then
		local reste = (math.atan2(-voulu.X, -voulu.Z) - c.Lacet + math.pi) % (2 * math.pi) - math.pi
		local maximum = Reglages.Rotation * etat.Tourne
		but = math.clamp(reste * 5, -maximum, maximum)
	end
	c.Rotation += (but - c.Rotation) * (1 - math.exp(-10 * dt))
	c.Lacet += c.Rotation * dt
	cap.CFrame = CFrame.Angles(0, c.Lacet, 0)

	local force = r:GetMass() * 700
	moteur.MaxAxesForce = Vector3.new(force, force, force)
	if montee then
		moteur.VectorVelocity = c.Vitesse + Vector3.new(0, montee, 0)
	elseif sol then
		local hauteur = Reglages.Racine.Hauteur - (if chute or not etat.Debout then BAISSE else 0)
		local suivre = math.clamp((sol + hauteur - r.Position.Y) * 10, -30, 14)
		moteur.VectorVelocity = c.Vitesse + Vector3.new(0, suivre, 0)
	end
end

return Conduite
