---
type: reference
tags: [ui, hud, tooling, studio-first, mobile, shop]
confidence: verified
sources: ["kit/builders/ui/", "kit/builders/tools/sync_ui_lib.py", "kit/tools/check.py", "data/tokens.json (2026-11-02c)", "[[Decision Register]]", "[[UI - Visual Style Tokens]]", "[[UI - Authoring UI in Studio]]", "[[UI - HUD Layout and Safe Zones]]", "_source-repos/build-a-bridge/game/builders/", "_source-repos/race-ducks/tools/tutorial_v2/"]
updated: 2026-12-01
---
# House UI Library

**TL;DR:** `kit/builders/ui/` holds edit-time Luau builders that author Julian's house UI as real instances in Studio: the HUD skeleton, every UI template, the Shop, Inventory, Daily Rewards, Settings and Codes screens, and the SimKit hero widgets (lock chip, restock countdown, capacity, roll button, next-buy bar, progress rail, income stack). Each builder is one self-contained `execute_luau` call. It is idempotent (a re-run replaces and never duplicates), stays at or under 1,200 instances and about 46 KB, and never yields. Every builder shares one component library (`UI.button`, `UI.panel`, `UI.card`, ...) that applies `data/tokens.json` exactly: chunky saturated studded headers over near-black striped bodies, 3–4 px Ink outlines, FredokaOne/BuilderSans, white text with a 9% stroke, and touch targets of 72 px or more.

Related: [[TableKit]] (its builders use the same library) · [[Starter Kit]] (the controllers that bind this UI) · [[UI - Visual Style Tokens]] · [[UI - Authoring UI in Studio]] · [[UI - HUD Layout and Safe Zones]] · [[UI Reference Gallery]] · [[Studio Build Rules]] · [[Decision Register]]

---

## 1. How the library works with `execute_luau`
- **No ModuleScript, no loadstring, no `_G`.** The canonical library is the block between `-- >>> UI_LIB BEGIN` and `-- <<< UI_LIB END` in `00_ui_lib.luau`. `python kit/builders/tools/sync_ui_lib.py` copies that block into every builder that has the markers. The copies drop the block's comment lines, which saves about 4 KB per call. `--check` fails if any copy has drifted. Result: any builder runs alone, in one call, with no in-memory dependency on another builder (Tech - Edit-Time Builder Workflow rule 1).
- **Edit the library only in `00_ui_lib.luau`**, then sync. Running `00_ui_lib.luau` by itself builds `StarterGui.__UILibSwatch`: every button variant, a panel, cards (Rare, Secret), a slot, a rarity tag, the currency row, a chip, a progress bar, a toast and all glyphs, on one screen for a screenshot of the look.
- **Idempotent:** `UI.replace` destroys what the builder owns before rebuilding it. Anything not built by a kit builder (no `KitBuilder` attribute) is first copied once to `ServerStorage.UIBackup.<Name>_Before_KitBuilder_<date>`.
- **Verified outside Studio** with `python -I -X utf8 kit/tools/check.py` (the one kit checker; `kit/builders/tools/luau_check.py` is a shim to it): strict analysis with both Luau solvers against the kit's typed Roblox stubs, then every builder executed twice in `tools/fake_studio.luau`. `sync_ui_lib.py --check` also fails when the library's colors, button recipes or HUD zones drift from `data/tokens.json`. The fake DataModel checks nil access, missing children, ColorSequence keypoints, hex colors, Gotham fonts, TextSize ≤ 100 and per-call instance counts. Identical instance totals after the second pass prove idempotency.

## 2. Run order (Edit mode, one call each, then save)
| # | Builder | Builds | Instances |
|---|---|---|---:|
| 0 | `00_ui_lib.luau` | optional style swatch `__UILibSwatch` | 367 |
| 1 | `10_hud.luau` | `HUD`, `Toasts`, `Tutorial` | 316 |
| 2 | `20_templates.luau` | `ReplicatedStorage.UITemplates`: Toast, FlyIcon, ShopCard, InventorySlot, RarityTag, QuestRow, DailyRewardCard, LeaderboardRow, PlusNPopup, ConfirmModal, ResultsPanel, TutorialBar, AttentionRing | 468 |
| 3 | `30_screens.luau` | `Shop`, `Inventory` (preview rows cloned from step 2) | 795 |
| 4 | `31_screens.luau` | `DailyRewards`, `Settings`, `Codes` | 627 |
| 5 | `40_hero_widgets.luau` | `UITemplates.Hero` (7 hero widgets) + the `PLACE` set cloned into `HUD.Hero` (§8). Re-run it after re-running `10_hud` | 316 (177 with no HUD) |
| – | `99_preview.luau` | screenshot helper: `show` one screen, `phone` (sets every AutoScale to the formula for a viewport), `templates` gallery, `restore` (run `restore` before saving) | – |
TableKit adds `kit/builders/tablekit/40–42` ([[TableKit]] §5). The screens were split into 30 and 31 because one call measured 1,422 instances, which is over the 1,200 limit.

## 3. Components (`UI.*`)
| Helper | Output (name contract) | Token source |
|---|---|---|
| `UI.screen(name, order, enabled)` | ScreenGui: `ResetOnSpawn=false`, `ZIndexBehavior=Sibling`, `ScreenInsets=CoreUISafeInsets` (D1), `SafeAreaCompatibility=None`, attribute `KitEnabled` | `nameContract.screenGui`, `layout.displayOrder` (HUD 0, panels 10, popups 20, toasts 30, tutorial 40) |
| `UI.cluster(parent, name, zone, w, h, touchSize?)` | Frame positioned by Scale + AnchorPoint, Offset content, UIScale `AutoScale`, attribute `TouchSize` | `layout.hudZones`, D5 |
| `UI.label(parent, name, text, role)` | TextLabel, white, Ink `TextStroke` = 9% of size. Roles: Title 52, Header 36, Button 32, Money 60 (BuilderSans Heavy), Body 26, Caption 22. It **asserts ≥ 22 px** (= 14 px on a phone at the 0.62 clamp). | `typography` |
| `UI.button(parent, name, variant, text, w, h)` | TextButton + `Corner` + `Outline` + `Shade` gradient + `Studs` + UIScale `Press` + `Label`, `AutoButtonColor=false`. It **asserts ≥ 72 px** (D4). Variants: Buy, Robux, Info, Close, HudMenu (exact `tokens.buttons`) + Sky, Berry, Sun, Grape | `buttons`, `textures.Studs` |
| `UI.panel(parent, title, w, h, headerHex?)` | `Panel` (UIScale `Pop`) > `Header` (fill, 4 px Ink, gradient `1 → 0.82 → 0.6`, studs 0.6, Title 52 left, `Actions` with red `Close` 72×72) + `Body` (`#08120A`, stripes 0.93, 2.5 px rim in the header hue) > `Content` | `panel` |
| `UI.panelScreen(...)` | the ScreenGui > `Holder` (AutoScale) > Panel structure for a modal screen | modalSizeScale (0.65 × 0.75 of 1280×720 = 832×540) |
| `UI.currency(parent, name, dataKey, ...)` | coin icon, BuilderSans amount (attribute `Bind=<dataKey>`), income/s in MoneyBright, a 72 px `[+]` (`Opens="Shop"`, `ShopTab`), row attribute `CounterTarget` | D2, D9 |
| `UI.hudButton(...)` | 96 px HudMenu square, icon slot, one-word label, hidden red `Badge` "!", `Opens` | Bible 29 |
| `UI.card(parent, name, rarity, w, h, item)` | rarity fill + `0 #FFF → 1 #AAAABE`, studs, `InnerEdge`, `IconRing.Icon`, `ItemName`, `RarityTag` (tier name always printed). Secret = black card, white stroke (D11). | `rarity` |
| `UI.slot`, `UI.rarityTag`, `UI.chip`, `UI.progress`, `UI.toast` | the inventory slot (104 px, rarity `Rim`), tier pill, Night pill chip, studded progress bar, toast pill (`Accent` recolored per kind) | – |
| `UI.glyph(parent, kind, px)` / `UI.icon(...)` | shape-art fallback icons (Coin, Gift, Basket, Bag, Book, Tag, Gear, Eye, Plus, Crown, Check, Lock) under an empty `Icon` ImageLabel (attribute `IconKey`). Upload real art, set `Icon.Image` and hide `Glyph`. | Bible: custom icons, no emoji |

## 4. Layout decisions
- **Zones (tokens `hudZones`):** CurrencyStack top-left (0.012, 0.02) · RightRail (0.988, 0.45), anchor (1, 0.5) · TopChips (0.5, 0.02) · Toasts (0.5, 0.19), top-center only (D3) · GoalBar (0.5, 0.86), anchor (0.5, 1).
- **Left rail (D42, tokens 2026-11-02c):** anchor (0, 1) at (0.012, 0.53): the rail's bottom edge sits above the D6 thumbstick zone (y ≥ 0.55) and it grows upward. `10_hud` reads it from `T.Zones.LeftRail`.
- **Touch targets:** everything interactive is ≥ 72 px at the reference (rails 96, buttons 80, header buttons and Close 72). `TouchSize` on each cluster lets `UIController` keep taps ≥ 44 px on screen. Note: tokens' `shortScreenHudMultiplier 0.85` would render a 72 px HUD button at 38 px on 667×375. ScaleMath's TouchSize floor corrects it, so keep `TouchSize` set on every HUD cluster.
- **Text floor:** 22 px at the reference is the smallest size the library allows (14 px on a phone).
- **Edit-mode screenshots:** `AutoScale` is 1 at edit time, so captures at 1280×720 are exact. For phone captures run `99_preview` with `MODE = "phone"`, take the capture, then run `restore`.

## 5. Values not in tokens.json (proposed additions, all flagged in code)
The decision-button recipes `Sky`, `Berry`, `Sun` and `Grape` (Buy weight, Ink 3 px, corner 8) moved INTO `tokens.json → buttons` on 2026-11-02 (version `2026-11-02c`), with the D42 left rail.

| Value | Used for | Why |
|---|---|---|
| Header gradient tint/shade `#D1D1D1 / #999999` | panel headers, step bar, round banner | tokens give `"tint"`/`"shade"` symbolically; derived from gradientLift 0.18 + drop 0.22 |
| `InnerEdge` stroke 3.5 @ 0.35, `IconRing` white @ 0.35 | cards | house row recipe ([[UI - Visual Style Tokens]] component recipes) |
| Price tag `#0A0E18` @ 0.40 with MoneyBright | ShopCard | house row recipe |

## 6. What the runtime does with it (kit controllers, not built here)
`UIController` sets every `AutoScale` (`ScaleMult`, `TouchSize`, `Hud`). `ButtonFx` animates every `Press`. `Screens` opens and closes by `Opens`/`Close`/`Pop`. `Toasts` clones `UITemplates.Toast` into `Toasts.Stack`. `CountUp` binds `Bind`, and `FlyToCounter` targets `CounterTarget`. Lists start empty except rows with `Preview = true`, which the runtime deletes before filling. Nothing at runtime calls `Instance.new` for UI.

## 7. Known gaps
- Not rendered in Studio yet. The first run may expose a property-level mistake the fake engine cannot see. Check the swatch first (`00_ui_lib`).
- Icons are shape art. The Robux glyph (`\u{E002}`) on price buttons must be checked visually; if it does not render, put an ImageLabel in place.
- The Daily Rewards panel is 1040 px wide at the reference (7 cards), so it relies on AutoScale on phones.
- No builder authors `StarterGui.Fx`, `Lighting.PanelBlur` or `Lighting.PanelDim`, which the kit controllers require ([[API|kit/API.md]] §8). Author them by hand ([[Starter Kit]] §4).

## 8. Hero widgets (SimKit HUD parts)
`40_hero_widgets.luau` authors the HUD parts the collector and simulator formats are built around. Templates go to `ReplicatedStorage.UITemplates.Hero`. The widgets a game shows are cloned into a full-screen `HUD.Hero` frame, positioned by the `PLACE` table at the top of the file. Every root has the attribute `Hero = "<Kind>"`, a UIScale `AutoScale` (UIController scales clones like any HUD cluster), and `TouchSize` when it has a button. The client binder is `StarterPlayerScripts/Controllers/SimKit/SimController.luau` (its header comment documents the contract). It finds widgets by the `Hero` attribute and their parts by name, so keep these names unique inside each widget.

| Widget | For | Name contract |
|---|---|---|
| `BaseLockChip` | Steal-a hero: the base lock timer, top-center | `Label` ("Base Locked 0:42" / "Base Open"), `Bar.Fill` (Size X = time left), `Lock` (Buy button, `SimAction = "LockBase"`), `Icon` (lock) |
| `RestockCountdown` | Grow-a and seed-shop formats: the global restock clock | `Label` ("Restock in 4m 12s"), `Open` (Info button, `Opens = "Shop"`, `ShopTab = "Stock"`), icon |
| `CapacityChip` | Any collector: filled slots | `Label` ("6 / 8"), `Full` (Berry pill, hidden until full), icon |
| `RollButton` | Egg and gacha formats: roll with the luck state | `Roll` (Grape 240×96, `SimAction = "RollUnit"`, `Table = ""`, `Label`), `Cost` (MoneyBright), `Luck.Label` (chip, hidden until a luck boost is active) |
| `NextBuyBar` | Tycoon (and collector) next purchase | `ItemName`, `Price`, `Eta` ("in 0:12"), `Progress.Fill` + `Progress.Label`, `Count` ("12 / 40") |
| `ProgressRail` | Tower, obby or round progress (vertical) | `Top` (goal text), `Track.Fill` (Size Y, grows from the bottom), `Track.Marker` (Position Y = 1 - progress), `Value` |
| `IncomeStack` | Money + income/s + [+] (replaces the kit currency row) | root `CounterTarget = "Money"`, `Amount` (`Bind = "Money"`), `Income` ("+12/s"), `Mult.Label` (hidden until the multiplier is above 1), `Plus` (`Opens = "Shop"`, `ShopTab = "Currency"`), `Coin` (icon) |

**Kit default `PLACE` (the collector set), at the 1280×720 reference:**
| Widget | Position / anchor (Scale) | Size (px) | HUD change |
|---|---|---|---|
| `IncomeStack` | (0.012, 0.02) / (0, 0) | 400×72 | hides `CurrencyStack` (D2) |
| `CapacityChip` | (0.012, 0.145) / (0, 0) | 200×44 | – |
| `BaseLockChip` | (0.5, 0.02) / (0.5, 0) | 360×80 | moves `TopChips` (boost chips + Hide UI) to (0.988, 0.02) / (1, 0), lists right-aligned, so the D3 toast zone at y 0.19 stays clear |
| `RestockCountdown` | (0.5, 0.714) / (0.5, 1) | 320×80 | – (8 px above the next-buy bar; its button sits right of x 0.35, outside the D6 thumbstick zone) |
| `NextBuyBar` | (0.5, 0.86) / (0.5, 1) | 560×88 | hides `GoalBar` |

Why these numbers: on a 1280×720 desktop (AutoScale 1.1) the money stack ends at 94 px and the capacity chip at 153 px, 9 px above the D42 left rail (top at 162 px). On a 667×375 phone the stack ends at 52 px (TouchSize keeps the [+] at 44 px) and the chip at 78 px, 16 px above the rail. The lock chip ends at 102 px, 35 px above the toasts. One boost chip next to the moved Hide UI button clears the lock chip; two or more can touch it at 1280 px wide, so a game that runs several boosts at once should move them.

**Editing `PLACE` for a game:** each entry is `{ widget = "<Kind>", zone = "<T.Zones key>" or { x, y, anchorX, anchorY }, hides = "<HUD cluster>"?, moves = { [cluster] = { zone = { x, y, ax, ay }, align = "Left" | "Center" | "Right"? } }? }`. Add `RollButton` for an egg format, `ProgressRail` for a tower, and remove `BaseLockChip` where nothing can be stolen. Each run first restores whatever a previous run hid or moved (attributes `HeroHidden`, `HeroX`/`HeroY`/`HeroAX`/`HeroAY`, `HeroAlign`), so changing `PLACE` and re-running never leaves stale HUD state. Keep interactive widgets out of the D6 zones (left 35% × bottom 45%, right 15% × bottom 30%, 8 px clearance) and inside the D7 budget: the lock, restock and roll buttons are contextual actions, not menu buttons, and a teleport bar counts as one (D46).

**Run order:** `10_hud` → `20_templates` → `30_screens` → `31_screens` → `40_hero_widgets`, then save. `10_hud` rebuilds `HUD` (which removes `HUD.Hero` and undoes the moves), so re-run 40 after it. Without `StarterGui.HUD` the builder still authors the templates and says to run `10_hud` first.
