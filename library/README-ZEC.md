# ZEC

**Library UI extraite du script Pulse Hub (Murder Mystery 2)** — fenêtre claire
Light par défaut (bases sombres dispo) : sidebar avec recherche, onglets à icônes Lucide, sections
collapsibles, accent Ocean (Crimson en sombre), sons d'interface, textures générées, watermark,
config sauvegardée. Un seul `loadstring`, aucune dépendance.

```lua
local Zec = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()
```

---

## Démarrage rapide

```lua
local Zec = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/Zec.lua"))()

-- environnement auto (globales de l'executor) — ou Zec.create(tonEnvironnement)
local zec = Zec.create()

local window = zec:CreateWindow({
	Title = "Mon Hub", Subtitle = "Murder Mystery 2", Footer = "v1.0", Initial = "Z",
	GuiName = "ZecHub", 
	LogoGlow = Color3.fromRGB(255, 122, 26), Accent = Color3.fromRGB(214, 68, 88),
	Size = Vector2.new(812, 584), Key = Enum.KeyCode.LeftControl,
	SidebarWidth = 208, Scale = 0.86, Density = "Compact", SearchText = "Search", Blur = false,
})

window:TabGroup("Principal")
local combat = window:Tab({ Name = "Combat", Icon = "swords" })
local section = combat:Section({ Title = "General" })

section:Toggle({
	Text = "Kill Aura", Default = false,
	Callback = function(value) print("Kill Aura:", value) end,
})

section:Slider({
	Text = "Aura Radius", Min = 1, Max = 20, Default = 8, Decimals = 1, Suffix = "m",
	Callback = function(value) print("Radius:", value) end,
})

section:Button({
	Text = "Kill All", Callback = function() print("Kill All!") end,
})

window:Notify({ Title = "Mon Hub", Text = "Chargé !", Kind = "success", Duration = 5 })
window:SetWatermark(true)
window:SetWatermarkTitle("ping 50ms")
```

La fenêtre s'ouvre/ferme avec la touche `Key` (ici `LeftControl`).

Exemple complet commenté : [`example-zec.lua`](example-zec.lua)

---

## Options de `CreateWindow`

| Option | Rôle |
|---|---|
| `Title`, `Subtitle`, `Footer`, `Initial` | textes affichés (sidebar + chargement) |
| `GuiName` | nom du ScreenGui créé |
| `Logo` | `rbxassetid://...` du logo |
| `LogoGlow` | couleur du halo derrière le logo |
| `Accent` | couleur d'accent (Ocean sur Light par défaut : `Color3.fromRGB(61, 155, 255)` ; Crimson sur les bases sombres) |
| `Size` | taille de la fenêtre (`Vector2.new(812, 584)` = taille Pulse) |
| `Key` | touche d'ouverture/fermeture (`Enum.KeyCode.LeftControl`) |
| `SidebarWidth` | largeur de la sidebar (208 chez Pulse) |
| `Scale` | échelle d'interface |
| `Density` | `"Compact"` ou `"Comfortable"` |
| `SearchText` | texte du champ de recherche |
| `Blur` | fond flouté derrière la fenêtre |
| `Intro` | table `{ Title, Subtitle, Duration }` : écran de chargement au démarrage (textes libres) |
| `UserPanel` | `true` : panneau profil joueur (avatar + pseudo) dans la sidebar |
| `StateDefaults` | valeurs par défaut de l'apparence (accent, densité, opacité...) |

Raccourci sans passer par `create` :

```lua
local window = Zec:CreateWindow({ Title = "Mon Hub", ... })
```

---

## API fenêtre

```lua
window:TabGroup("Nom du groupe")            -- groupe d'onglets dans la sidebar
local tab = window:Tab({ Name = "Combat", Icon = "swords" })
window:SelectTab(tab)                       -- changer d'onglet actif
window:Notify({ Title = "...", Text = "...", Kind = "success", Duration = 5 })
window:SetWatermark(true)                   -- barre FPS/ping en haut
window:SetWatermarkTitle("texte libre")
window:SetOpacity(0.85)                     -- transparence du fond (0.5 à 1, sauvegardé)
window:SetAccent(Color3.fromRGB(255, 122, 26))
window:SetDensity("Compact")
window:SetBlur(true)
window:Toggle()                             -- ouvrir/fermer
window:Destroy()                            -- tout supprimer
```

### Intro de chargement

```lua
local window = zec:CreateWindow({
	Title = "Mon Hub",
	Intro = { Title = "Mon Hub", Subtitle = "Chargement...", Duration = 2.2 },
	...
})
-- raccourcis possibles : LoadingTitle / LoadingSubtitle / LoadingDuration
-- Intro = false pour désactiver. Un clic pendant l'intro la fait passer.
window:FinishIntro()   -- passer l'intro manuellement
```

Grand logo qui se réduit en fondu (750→200), halo plein écran qui monte lentement, textes sous le logo, sortie en zoom du halo. Logo : `Intro.Logo` ou l'option `Logo` de la fenêtre, sinon tuile accent en dégradé avec l'initiale (option `Initial`, 3 lettres max). Teinte du halo : `LogoGlow`, sinon l'accent du thème.

### Dialogs / confirmations

Carte et boutons avec le même dégradé que le reste de l'UI, tuile icône et apparition en pop.

```lua
window:Dialog({
	Title = "Supprimer ?", Text = "Cette action est irréversible.",
	Buttons = {
		{ Text = "Annuler" },
		{ Text = "Supprimer", Primary = true, Callback = function() ... end },
	},
})

-- raccourci oui/non
window:Confirm("Quitter ?", "Tes réglages seront sauvegardés.", function() ... end)
window:Confirm({ Title = "...", Text = "...", ConfirmText = "Oui", CancelText = "Non",
	Callback = function() ... end })
```

### Profils de config nommés

Un profil enregistre **tout** l'état de la fenêtre (valeurs des widgets +
apparence) sous un nom, dans la config sauvegardée :

```lua
window:SaveProfile("Perso")        -- enregistre l'état actuel
window:LoadProfile("Perso")        -- restaure + réapplique l'apparence
window:DeleteProfile("Perso")
local noms = window:ListProfiles() -- noms triés
window:OpenProfiles()              -- fenêtre graphique save / charger / supprimer
```

### Panneau profil joueur

```lua
local window = zec:CreateWindow({ ..., UserPanel = true })
```

Affiche l'avatar (pastille miniature du joueur, initial en repli) et le
pseudo dans la sidebar, juste au-dessus du pied de page. Visible quand la
sidebar est déployée.

### Bouton Discord (obligatoire)

Chaque fenêtre affiche automatiquement un bouton **Discord** dans le pied
de la sidebar (logo + libellé, dégradé indigo), au-dessus du numéro de
version et sous le panneau profil s'il est activé. Il est **intégré à la
library** : aucune option ne permet de le retirer ni de changer son lien
d'invitation (`https://discord.gg/nqVTXUeDHk`, immuable). Au clic, le lien
est copié dans le presse-papiers quand l'executor le permet, sinon il
s'affiche dans une notification. Le logo est une texture générée par la
library (aucun asset externe requis) ; sur les executors sans APIs
fichiers, le bouton reste affiché avec le texte seul. Masqué quand la
sidebar est repliée.

### Onglets Theme et Config (toujours présents)

La fenêtre crée automatiquement, dans un groupe **Système** toujours affiché
en dernier dans la sidebar :

- **Theme** : base de couleurs, preset d'accent + colorpicker, police, rayon
  des coins, échelle du texte et de l'interface, opacité du fond, densité,
  flou, sons + volume, style et intensité du fond, style de cartes, options
  de sidebar (libellés de groupes, watermark, liste des touches...). Tout est
  sauvegardé comme le reste de l'apparence.
- **Config** : profils de config nommés (nom + enregistrer, puis charger /
  supprimer dans la liste), réinitialisation de l'apparence, destruction de
  l'UI (avec confirmation).

Tu n'as rien à créer : ils sont là dans toutes les fenêtres.

### Fond légèrement transparent

Par défaut, le fond de la fenêtre est à **93 % d'opacité** (`Opacity = 0.93`)
— juste assez pour voir légèrement le jeu derrière sans perdre la lisibilité.
Règle-le à tout moment avec `window:SetOpacity(valeur)` (0.5 = très
transparent, 1 = opaque) : la valeur est sauvegardée comme le reste de
l'apparence. Le bouton « réinitialiser l'apparence » des réglages ramène
l'opacité à 0.93.

---

## Widgets (sur une section)

```lua
local section = tab:Section({ Title = "General" })

section:Toggle({ Text = "Kill Aura", Default = false,
	Callback = function(value) end })

section:Slider({ Text = "Radius", Min = 1, Max = 20, Default = 8,
	Decimals = 1, Suffix = "m", Callback = function(value) end })

-- Barre de progression : pilotable depuis ton code
local barre = section:ProgressBar({ Text = "Chargement", Default = 0, Min = 0, Max = 100,
	Suffix = "%", Callback = function(value) end })
barre:Set(42)          -- valeur + callback
barre:SetSilent(42)    -- valeur sans callback
barre:SetRatio(0.42)   -- raccourci 0..1
local v, r = barre:Get(), barre:GetRatio()

-- Dropdown simple : options au format {code = "...", label = "..."}
section:Dropdown({ Text = "Gun",
	Options = {{code = "alpha", label = "Alpha"}, {code = "beta", label = "Beta"}},
	Default = "alpha", Callback = function(value) end })

-- Dropdown multiple
section:Dropdown({ Text = "Targets", Multi = true,
	Options = {{code = "coins", label = "Coins"}},
	Default = {}, Callback = function(values) end })

section:Button({ Text = "Kill All", Callback = function() end })

section:Keybind({ Text = "Fly Key", Default = Enum.KeyCode.F,
	Callback = function(key) end })

section:Colorpicker({ Text = "ESP Color", Default = Color3.fromRGB(214, 68, 88),
	Callback = function(color) end })

section:Label({ Text = "Texte libre" })
local container = section:Container()       -- zone libre pour du contenu custom
```

Chaque widget renvoie un **handle** pour le piloter par le code
(ex. changer la valeur d'un dropdown ou ses options plus tard).

Les icônes d'onglets utilisent les noms du catalogue Lucide
(`"swords"`, `"shield"`, `"house"`, `"map-pin"`, `"shopping-cart"`, `"eye"`...),
environ 1 850 icônes disponibles.

---

## Fichiers créés

La library stocke ses données dans le dossier **`ZecUI/zec/`** de ton
executor (créé automatiquement si `writefile` est disponible) : config
d'apparence, cache de sons et textures générées (`ZecUI/zec/tex/`).
Sans accès fichiers, tout fonctionne en mémoire.

---

## Notes

- **Version** : `Zec.Version` (`"1.0.0"`).
- Thème clair **Light** par défaut + preset Ocean sur Light (Crimson sur les bases sombres) ; fond gris clair, boîtes blanches distinctes du fond, dégradés sur les cartes. Bases sombres (Midnight, Graphite…) et accent modifiables via
  les réglages d'apparence de la fenêtre (`SetBase`, `SetAccent`...).
- `Zec.create(environnement)` accepte un environnement explicite (table
  de globals) ; sans argument, il est construit automatiquement.
- Fichier source : [`Zec.lua`](Zec.lua) (~8 800 lignes, code de rendu
  original de Pulse Hub).
