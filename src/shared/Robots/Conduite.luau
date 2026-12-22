--!strict
-- Fait avancer la racine d'un robot : même code pour un joueur (sur son écran) et pour l'IA (serveur).

local Reglages = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)
local Equilibre = require(script.Parent.Equilibre)
local Turbo = require(script.Parent.Turbo)

export type Conduite = { Vitesse: Vector3, Lacet: number, Rotation: number, Turbo: Turbo.Etat }

local Conduite = {}

local PRISE = 0.45 -- allure pendant qu'une pince tient une patte
local TOMBE = 0.2 -- allure maximum pendant une chute : il rampe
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

-- Peut-il sauter ou s'élancer ? Pas en tombant, tenu, en garde, en réparation ou sans aucune patte.
local function libre(modele: Instance): boolean
	return not (
		modele:GetAttribute("Detruit")
		or modele:GetAttribute("Chute")
		or modele:GetAttribute("Prise")
		or modele:GetAttribute("Bloque")
		or modele:GetAttribute("Repare")
	) and Equilibre.etat(modele:GetAttribute("Pattes") :: string?).Restantes > 0
end

function Conduite.sauter(c: Conduite, r: BasePart): boolean
	return r.Parent ~= nil and libre(r.Parent) and Turbo.sauter(c.Turbo)
end

function Conduite.dash(c: Conduite, r: BasePart, vers: Vector3): boolean
	return r.Parent ~= nil and vers.Magnitude > 0.1 and libre(r.Parent) and Turbo.dash(c.Turbo, vers.Unit)
end

-- `voulu` : direction dans le monde, longueur 0 à 1. `turbo` : saut maintenu, pour voler.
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
	if modele:GetAttribute("Repare") then
		allure = 0
	end
	if chute then
		allure = math.min(allure, TOMBE)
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
