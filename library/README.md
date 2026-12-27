# ZecUI

**Library UI universelle pour scripts Roblox, réplique du style Pulse Hub** — dark, sidebar,
cartes arrondies, accent bleu, **sons d'interface**, loading screen, watermark. Comme Rayfield
ou WindUI : un seul `loadstring`, zéro dépendance, compatible executor.

```lua
local ZecUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/dfgththvdhdghvdth/test/main/library/ZecUI.lua"))()
```

---

## Compatibilité executor

- **Syntaxe 100 % Lua 5.1** : aucun `+=`, `continue`, interpolation, itération généralisée —
  fonctionne même sur les executors qui n'implémentent que partiellement Luau.
- **Aucune API executor requise** : tout est dégradé proprement.
  - Parentage : `gethui()` → `CoreGui` → `PlayerGui`, avec `syn.protect_gui` / `protectgui` si dispo.
  - Config : `writefile/readfile` optionnels — sans eux, `SaveConfig/LoadConfig` renvoient `false`.
  - **Sons** : assets natifs `rbxasset://` (aucune requête, aucun ID risqué).
- **Testée** : compilation Luau 0 erreur + suite d'exécution complète simulée
  (tous les widgets, flags, alias, sons, loading, keybinds).

---

## Démarrage rapide

```lua
local Window = ZecUI:CreateWindow({
    Title = "ZEC Hub",
    Subtitle = "Murder Mystery 2",
    Footer = "v1.0",
    GuiName = "ZecHub",
    Theme = "Dark",                          -- "Dark" (Pulse Hub) / "Crimson" / "Light"
    Accent = Color3.fromRGB(255, 150, 60),   -- orange Pulse (défaut)
    Logo = "rbxassetid://102076719808486",   -- logo image dans la topbar
    LogoGlow = Color3.fromRGB(255, 122, 26), -- couleur du glow du logo
    SearchText = "Search",                   -- placeholder de la recherche
    ToggleKey = Enum.KeyCode.RightControl,   -- ignorée pendant la frappe
    Size = UDim2.fromOffset(812, 584),       -- taille Pulse Hub (redimensionnable + bouton maximiser)
    SidebarWidth = 208,
    OpenButton = true,                       -- bouton flottant de réouverture
    Sounds = true,                           -- sons d'interface
    LoadingEnabled = true,                   -- loading screen (défaut true)
    LoadingDuration = 1.4,
    Watermark = false,                       -- HUD FPS/ping/version
    KeybindList = true,                      -- panneau KEYBINDS bas-gauche
})

local Tab = Window:Tab({ Name = "Combat", Icon = "swords" })
local Section = Tab:Section("Silent Aim")
Section:Toggle({ Text = "Enabled", Default = false, Callback = function(v) print(v) end })
```

---

## Ce qui reprend l'interface Pulse Hub

| Élément | Détail |
|---|---|
| Palette | exacte Pulse Hub : fond noir `0b0b0e`, cartes `151518`, **accent orange** `255,150,60`, onglet actif rouge sombre `125,0,12` |
| **Sections en cartes** | sombres, arrondies, **collapsibles** (icône + chevron, `Section:SetCollapsed(bool)`) |
| Page header | titre + description de l'onglet (`Tab({ Name, Icon, Desc })`) |
| Topbar | logo initiale + titre + sous-titre, drag, minimize, close |
| Sidebar | onglets à icônes avec **barre de recherche**, groupes, pastilles (badges) |
| **Sons** | clics, switchs, whoosh d'ouverture, notifications — tout configuré |
| Loading screen | logo + spinner à l'ouverture, puis pop animé de la fenêtre |
| Notifications | icône du kind, **barre de progression**, boutons d'action |
| Redimensionnement | poignée en bas à droite (min/max clamps) |
| Panneau KEYBINDS | liste des binds actifs en bas à gauche (comme Pulse Hub) |
| Watermark | HUD FPS / ping / version, déplaçable (`Watermark = true`) |

---

## Deux styles d'API au choix

### Style natif ZecUI (type WindUI)

`Window:Tab(...)` → `Tab:Section(...)` → `Section:Toggle/Slider/Dropdown/...`

### Style Rayfield / WindUI (alias intégrés)

Mêmes noms de méthodes et d'options que Rayfield — les scripts trouvés en ligne se copient-collent :

```lua
local Tab = Window:CreateTab("Combat", "swords")
local Section = Tab:CreateSection("Silent Aim")
Section:CreateToggle({ Name = "Enabled", CurrentValue = false, Flag = "aim" })
Section:CreateSlider({ Name = "FOV", Range = {30, 360}, Increment = 1, CurrentValue = 120 })
Section:CreateDropdown({ Name = "Part", Options = {"Head", "Torso"}, CurrentOption = {"Head"} })
Section:CreateDropdown({ Name = "Multi", Options = {"A","B"}, CurrentOption = {"A"}, MultipleOptions = true })
Section:CreateButton({ Name = "Rejoin" })
Section:CreateInput({ Name = "Webhook", PlaceholderText = "https://..." })
Section:CreateKeybind({ Name = "Bind", CurrentKeybind = "Q" })
Section:CreateParagraph({ Title = "Note", Content = "Texte" })
Section:CreateLabel("Simple texte")
Section:CreateDivider()
Section:CreateColorpicker({ Name = "Couleur", Default = Color3.new(1,0,0), Transparency = 0.3 })

-- Widgets posés directement sur l'onglet (section implicite "Options") :
Tab:CreateToggle({ Name = "Direct" })
```

Mapping automatique : `Name/Title → Text`, `CurrentValue → Default`, `Range → Min/Max`,
`Increment → Decimals`, `MultipleOptions → Multi`, `CurrentOption → Default` (array ou map),
`CurrentKeybind → Default`, `PlaceholderText → Placeholder`, `Content → Text` (paragraphs).
Le style WindUI (`Title =` au lieu de `Text =`) est aussi accepté sur tous les widgets natifs.

---

## Widgets — tous les détails

Chaque widget accepte `Text` **ou** `Title`/`Name`, `Desc`/`Description`, `Tooltip` (infobulle),
`Callback`, et `Flag` (config). Handles : `Get()`, `:Set(v, silent?)`, `:SetSilent(v)`.

### Toggle `{ Text, Desc, Default, Callback, Flag, Tooltip }`
Interrupteur animé, son de switch (pitch différent on/off).

### Slider `{ Text, Min, Max, Default, Decimals, Callback, Flag, Suffix, InputBox, Live, Tooltip }`
- `Suffix = "deg"` → affichage « 120 deg » (comme Rayfield)
- `InputBox = true` → champ numérique éditable à la place du label
- `Live = true` → callback à chaque mouvement (sinon au relâchement)

### Dropdown `{ Text, Options, Default, Multi, Callback, Flag, PlaceHolder, Tooltip }`
- `Options` : strings **ou** `{ { code = "Head", label = "Head" } }`
- `Multi = true` : sélection multiple + boutons **Tout / Aucun**
- **Recherche intégrée** dès 8 options
- Handle : `Get()`, `Set(v, silent)`, `SetOptions(newOptions)`, `Open()/Close()/Toggle()`

### Colorpicker `{ Text, Default, Alpha/Transparency, Callback, Flag, Tooltip }`
Popup : carré S/V + teinte + alpha + champ hex + **6 couleurs récentes** cliquables.
Callback reçoit `(Color3, transparency)`. Handle : `Get()`, `GetAlpha()`, `Set(color, alpha, silent)`.

### Keybind `{ Text, Default, Callback, Flag, Mode, OnPressed, OnModeChanged, Tooltip }`
Chip de capture (clavier/souris), `Escape` efface. `Default` : `EnumItem` ou string (`"Q"`).
- `Mode = "Always" | "Toggle" | "Hold"` → chip cliquable style Rayfield ;
  `OnPressed(pressed)` est appelé selon le mode ; Handle : `GetMode()/SetMode()`
- apparaît automatiquement dans le panneau KEYBINDS

### ToggleKey `{ Text, Default, Bind, Callback, OnBind }`
Toggle + bind : **appuyer sur la touche inverse le toggle**. Retourne `(toggle, keybind)`.

### Button `{ Text, Icon, Callback }` / MultiButton `{ Buttons = { {...}, ... } }`
Bouton pleine largeur avec hover / rangée de boutons côte à côte.

### Input `{ Text, Placeholder, Default, Callback }`
Champ texte (callback sur Entrée). Handle : `Get()`, `Set(text)`.

### Label `{ Text }` / Paragraph `{ Title, Text, Icon }` / Divider / Note
Texte muet / bloc de texte (RichText, icône) / ligne / paragraphe d'info.

### Container `{ Height, Size }`
Frame libre pour héberger vos propres GUIs (listes de joueurs, grids…).

---

## Icônes

124 icônes lucide intégrées + alias legacy : `house`, `swords`, `gear`, `eye`, `zap`, `user`,
`coins`, `ghost`, `crown`, `rocket`… ou asset direct `"rbxassetid://123456"`, ou `"none"`.
`ZecUI.Icons.List()` renvoie tous les noms.

---

## Notifications

```lua
ZecUI:Notify({
    Title = "Titre",
    Content = "Message",       -- Content / Text / Description
    Kind = "success",          -- "info" | "success" | "warning" | "error" (icône + son)
    Duration = 4,
    Buttons = { { Text = "OK", Callback = function() end } },
})
```

---

## Config (flags)

```lua
-- déclarez Flag = "nomUnique" sur les widgets, puis :
ZecUI:SaveConfig("default")     -- écrit ZecUI/configs/default.json
ZecUI:LoadConfig("default")     -- applique tout
ZecUI:DeleteConfig("default")   -- supprime (delfile requis)
ZecUI:ListConfigs()             -- liste (listfiles requis)
ZecUI:GetFlag("aim")            -- valeur d'un flag
ZecUI:SetFlag("aim", true)      -- écrit un flag
ZecUI:GetFlags() / ZecUI:SetFlags({...})
```

---

## Sons (configurables)

```lua
ZecUI.Sounds.Enabled = false          -- coupe tout
ZecUI.Sounds.Toggle()                 -- coupe/active
ZecUI.Sounds.Volume = 0.3             -- gain global
ZecUI.Sounds.Ids.click = "rbxassetid://..."  -- remplacez par vos assets
```
Sons joués : `click` (boutons/onglets), `switch` (toggles), `swoosh` (ouverture, dropdowns,
colorpicker), `tick` (slider, keybind), `notify`/`success` (notifications).
Par fenêtre : `CreateWindow({ Sounds = false })`.

---

## Thème

```lua
ZecUI.SetTheme("Light")                      -- ou Theme.Load("Dark", accent)
ZecUI.SetAccent(Color3.fromRGB(255, 122, 26))-- accent partout, à chaud
ZecUI.Theme.Register("Nord", { Background = Color3.fromHex("2e3440"), ... })
ZecUI.Theme.Load("Nord")
-- tokens à chaud : Background, Sidebar, Surface, Surface2, Elevated, Line,
-- Text, Muted, Faint, Accent, OnAccent, Success, Warning, Danger
```

---

## Cycle de vie

```lua
Window:SetTitle("Nouveau titre", "sous-titre") -- topbar + logo + bouton
Window:SetAccent(color) / Window:Toggle() / Window:SetVisible(bool)
Window:SelectTab("Combat") / Tab:SetBadge(true)
Window:GetBinds() / Window:ShowKeybindList(true)
Window.OnDestroy = function() end              -- cleanup
Window:Destroy()                               -- détruit tout
ZecUI:Unload()                                 -- fenêtre + notifications
ZecUI:Destroy()                                -- raccourci fenêtre active
```

Une seule fenêtre à la fois (recréable après Destroy). Redimensionnement par la poignée
bas-droit ; drag par la topbar ; `ToggleKey` ignorée pendant la frappe.

---

## Fichiers

- `ZecUI.lua` — la library complète (~3150 lignes, documentée, quick-reference en fin de fichier)
- `example.lua` — démo commentée de toute l'API (natif + alias + toutes les features)
- `README.md` — ce document
