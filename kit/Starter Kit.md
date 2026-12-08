---
type: reference
tags: [tech, tooling, networking, data, economy, analytics, monetization, ui]
confidence: verified
sources: ["kit/src/", "kit/tests/", "kit/tools/check.py", "_source-repos/race-ducks/src/", "_source-repos/race-ducks/tools/StudioSync.luau", "https://madstudioroblox.github.io/ProfileStore/api/", "https://create.roblox.com/docs/production/monetization/developer-products", "https://create.roblox.com/docs/production/analytics/funnel-events", "data/tokens.json", "[[Decision Register]]"]
updated: 2026-12-01
---
# Starter Kit

**TL;DR:** `kit/` is a drop-in, `--!strict`, type-checked and tested Luau skeleton for every new Julian game. It has a boot (`Main` + `ORDER`), a typed remote registry with the full validation ladder, ProfileStore data, the one money path, idempotent ProcessReceipt, passes, flags, analytics funnel, soft shutdown, admin, a LiveGuard audit, and the house UI controllers (AutoScale, ButtonFx, Screens, Toasts, CountUp, FlyToCounter, PopupGate, purchases). **Copy it, author the UI and remotes in Studio, change the Config, and build only the game loop.** Contract for other code: [[API|kit/API.md]].

**Status (2026-11-02):** 85 kit files (plus the 15 TableKit runtime files from the parallel agent) pass `luau-analyze --mode=strict` with **both** the new and the old solver, and have **0** warnings against typed Roblox stubs. 22 specs (430 checks) pass in standalone `luau.exe`. One of them boots every server service as a *live* server on a fake engine and plays join, money, ladder, receipts, failed load, passes, flags and admin. **Not yet run inside Studio**: after installing, check Studio's Script Analysis window and ask Julian to save and press F5 (Bible 3).

Related: [[Tech - Starter Template Spec]] · [[Tech - Project Architecture]] · [[Tech - Remote Registry Code (Luau)]] · [[Tech - Monetization Code (ProcessReceipt)]] · [[Studio Build Rules]] · [[Decision Register]] · [[Race Ducks - Reusable Modules]]

---

## 1. What's here
```
kit/
  API.md                  public contract (exact names other code may use)
  Starter Kit.md          this note
  src/                    mirrors the Studio tree (Studio is the source of truth; StudioSync layout)
    ReplicatedStorage/Shared/
      Boot.luau           Init -> Start loader both Mains use
      Types.luau          PlayerData schema          Migrations.luau   versioned save upgrades
      Config/             Theme (GENERATED) Economy Products Flags Sounds Analytics Net LiveOps UI Data Variants Tunables SimKit
      Net/                Net (server+client) Remotes (the registry) Ladder (pure rungs)
      Util/               Format RateLimiter Signal Trove Validate IncomePrice
      UI/                 ScaleMath PopupRules ToastQueue MotionMath ShopRules (pure) + Motion (tween helper)
      EconomyRules ReceiptRing FlagRules AnalyticsRules LiveGuardRules OfflineEarnings DataDelta   (pure)
      Variants Tunables   A/B arms; per-player Creator Hub Configs values
      TableKit/ SimKit/ Game/   genre kits (pure rules + remote fragments) and the game's own remote fragment
    ServerScriptService/
      Main.server.luau    the only server Script
      AdminList.luau      admin UserIds (server-only)
      Services/           FlagService SoftShutdown DataService AnalyticsService EconomyService
                          PurchaseService PassService AdminService LiveGuard   (+ TableKit/, SimKit/)
    StarterPlayer/StarterPlayerScripts/
      Main.client.luau    the only client script
      Controllers/        DataController SoundController UIController ButtonFx Screens Toasts CountUp
                          FlyToCounter PopupGate PurchaseController ShopController (+ TableKit/, SimKit/)
  tests/                  *.spec.luau (pure, Studio-compatible) + T.luau + run.luau + sim/ + stubs/
  tools/                  check.py (analyze/test/builders/boot/order, --game)  gen_theme.py  build_remotes.luau
  builders/               edit-time builders: ui/ (House UI Library.md) and tablekit/ (TableKit.md)
```

## 2. Module index
| Module | Does | Spec | Port of |
|---|---|---|---|
| `Shared/Boot` | Requires ORDER (pcall each), warns about missing/unlisted modules, Init all then Start all (pcall each) | Boot.spec | race-ducks Main |
| `Shared/Net/Net` | `Net.Server.on/handle/fire/fireAll/fireList/violation/boot`, `Net.Client.fire/invoke/on`, the ladder | Ladder.spec + Server.sim | vault registry + bab SecurityService |
| `Shared/Net/Remotes` | The one list of remote names and arg specs; merges genre fragments | Remotes.spec | vault registry |
| `Shared/Util/Format` | `short` (exact < 100K, then 3 sig figs K…Dc), `commas`, `timer` ("6h 50m"/"3m 09s"/"42s"), `clock`, `percent`, `plus` | Format.spec | race-ducks Format |
| `Shared/Util/RateLimiter` | Token bucket with an injectable clock; `take` is used by Net | RateLimiter.spec | race-ducks |
| `Shared/Util/Signal`, `Trove` | Signal (Connect/Once/Fire), cleanup owner | Signal/Trove.spec | race-ducks |
| `Shared/Util/Validate` | `number/string/enum/boolean/optional/array/keyOf/instance/vector3` + predicates | Validate.spec | race-ducks + vault Check |
| `Shared/Util/IncomePrice` | Prices and rewards in seconds of income (Bible 38) | IncomePrice.spec | race-ducks |
| `Shared/Migrations` | Versioned `k -> k+1` steps after Reconcile, never downgrades | Migrations.spec | race-ducks |
| `Shared/EconomyRules` | add/spend math (finite, floor/ceil, cap), reason -> analytics type | EconomyRules.spec | race-ducks Economy |
| `Shared/ReceiptRing` | PurchaseId ring (idempotent receipts) | ReceiptRing.spec | ProfileStore docs |
| `Shared/FlagRules` | Sanitize overrides, fail closed | FlagRules.spec | race-ducks Flags |
| `Shared/AnalyticsRules` | Budget, once-per-account steps, client allow-list | AnalyticsRules.spec | race-ducks FunnelRules |
| `Shared/Variants` (+ `Config/Variants`) | A/B/C tests: stable hashed arms or Roblox Experiments via Tunables, `Test:Arm` tags in CustomField03, Studio overrides, dropped arms ([[Loops - Experiment Playbook]], D60) | Variants.spec + Server.sim | vault (new) |
| `Shared/LiveGuardRules` | Mock store never live, receipts held from Mock profiles, Id 0 free only in Studio, audit | LiveGuardRules.spec | race-ducks LiveGuard |
| `Shared/OfflineEarnings` | 10% of income, ≤4 h and ≤½ of the last session (D37) | OfflineEarnings.spec | Decision Register |
| `Shared/DataDelta` | Path deltas for replicated data: `diffKey` (changed paths only; collapses to the whole key past a budget or on a shape change), `apply`, `copy` (Bible 56a) | DataDelta.spec | vault Bible 56a |
| `Shared/UI/ShopRules` | Which products the generic Shop lists per tab (Featured, Passes, Currency), order, Owned, paid-random hiding | ShopRules.spec | 30_screens Shop |
| `Shared/UI/ScaleMath` | AutoScale formula from tokens + 44 px tap floor (D4) | ScaleMath.spec | tokens.json |
| `Shared/UI/PopupRules` | D8 popup manners, priority pick | PopupRules.spec | race-ducks PopupGate |
| `Shared/UI/ToastQueue`, `MotionMath` | ≤3 toasts, dedupe; count-up length, easing, arcs | ToastQueue/MotionMath.spec | UI notes |
| `Config/Theme` | **Generated** from `data/tokens.json` | Theme.spec + `gen_theme.py --check` | tokens |
| `Services/DataService` | ProfileStore adapter: lock, kick on failed load, Reconcile, migrate on a copy, snapshot + per-frame delta batches (`Replicate` marks a key dirty, one Heartbeat flush sends changed paths only, `Flush`), nothing kept for a player who left mid-load, `SaveNow` | Server.sim | race-ducks |
| `Services/EconomyService` | `AddMoney/SpendMoney/GetMoney`, the only money path | Server.sim | race-ducks |
| `Services/PurchaseService` | One ProcessReceipt: ring, inFlight, confirmed save, then `PurchaseGranted`; one-time products; policy | Server.sim | race-ducks Monetization |
| `Services/PassService` | `UserOwnsGamePassAsync` with retries, `Pass_<Key>` attributes, a client claim only starts verification | Server.sim | race-ducks + PassVerify |
| `Services/FlagService` | DataStore overrides + MessagingService push + `Flag_<Name>` attributes | Server.sim | race-ducks |
| `Services/AnalyticsService` | Budgeted, pcall'd wrapper; onboarding funnel; economy sums; `ReportStep` | Server.sim | race-ducks |
| `Services/SoftShutdown` | Holding-server soft shutdown | (analyzed) | race-ducks Shutdown |
| `Services/AdminService` | `money / flag / kick / audit / receipt`, gated on the server on every call | Server.sim | race-ducks Admin (small) |
| `Services/LiveGuard` | Boot audit of test patches (warns live) | Server.sim | race-ducks LiveGuard |
| `Controllers/*` | Client UI behavior over the authored name contract (§4). `DataController` applies delta batches; `ShopController` fills the generic Shop (tabs, product rows cloned from `UITemplates.ShopCard`, `registerTab` for a genre kit's Stock tab) | pure parts spec'd | UI - Implementation Patterns |

## 3. Install into Studio
Studio is the source of truth. Install scripts, then author the instances (§4), then save. Get the install list in **dependency order**, with Mains last:
```
python -I -X utf8 kit/tools/check.py order          # one path per line, relative to kit/src
python -I -X utf8 kit/tools/check.py order --lua    # the same as `local FILES = { ... }` for StudioSync
```
File -> instance: `X.luau` = ModuleScript `X`, `Main.server.luau` = Script `Main`, `Main.client.luau` = LocalScript `Main`. A folder is a Folder (except the existing `StarterPlayer/StarterPlayerScripts`).

### Path A: Studio MCP (Roblox's built-in server), small batches
The old community `roblox-studio` server's `create_object` / `set_script_source` / `get_script_analysis` are gone (see [[Tech - Studio MCP Tool Reference]] §8). With the built-in server:
1. **Folders:** one `execute_luau` call (edit DataModel) that creates the Folders, idempotently, for `ReplicatedStorage/Shared` and its `Config`, `Net`, `Util`, `UI` folders, plus `ReplicatedStorage/Packages`, `ServerScriptService/Services` and `StarterPlayer/StarterPlayerScripts/Controllers`.
2. **ProfileStore:** see §3.1.
3. **Each file in `order` output:** create the ModuleScript/Script/LocalScript and set its source with `multi_edit` (or an `execute_luau` call that sets `.Source`), about 10 files per batch. Check with `luau-analyze` / `kit/tools/check.py` locally; the built-in server has no analysis tool.
4. **Remotes:** run `kit/tools/build_remotes.luau` with `execute_luau` (target `edit`). It prints and returns a summary like `8 remotes ... 9 created`. Never call `task.wait` in that call.
5. Author the UI and assets (§4), screenshot them, then **save the place** (D69). Always save before `start_stop_play` (formerly `start_playtest`; Bible 3).

### Path B: race-ducks StudioSync (whole tree at once)
1. Copy `kit/src/*` into the new game repo's `src/`, and `kit/tests/{T.luau, *.spec.luau}` into `src/ReplicatedStorage/Tests/`. `run.luau`, `sim/` and `stubs/` stay out of Studio.
2. Copy `_source-repos/race-ducks/tools/StudioSync.luau` into the repo's `tools/`, and paste the `order --lua` output as its `FILES` list.
3. Serve `src/` with `python -m http.server 34899 --bind 127.0.0.1` (run from `src/`). Enable *Game Settings → Security → Allow HTTP Requests* in that place. Then `execute_luau` StudioSync in Edit mode.
4. Drift-check before every later sync: patch hunks into Studio and never blind-overwrite (Bible 2). Then steps 4–5 of Path A.

### 3.1 Install ProfileStore (third-party, not vendored)
ProfileStore is by MadStudioRoblox (loleris), MIT licensed. Get it from its official source (the GitHub repo or Creator Store linked from https://madstudioroblox.github.io/ProfileStore/) and put the ModuleScript at **`ReplicatedStorage/Packages/ProfileStore`**. DataService errors at require time with a clear message if it's missing. The kit only uses the documented API (`New`, `StartSessionAsync` + `Cancel`, `Mock`, `IsClosing`, `Profile.Data/LastSavedData/IsActive/Reconcile/AddUserId/Save/EndSession/OnSave/OnLastSave/OnAfterSave/OnSessionEnd`), typed in `DataService` and stubbed in `tests/stubs/ProfileStore.luau`. Studio testing needs *Enable Studio Access to API Services*. A Studio Mock patch (`ProfileStore.New(...).Mock`) is allowed **only** in Studio: LiveGuard swaps it out on live servers.

## 4. Author in Studio (the code never creates these)
| Object | Notes |
|---|---|
| `ReplicatedStorage/Remotes/*` | Run `kit/tools/build_remotes.luau` (idempotent: re-running replaces a wrong class and never duplicates; extra remotes are listed, or deleted with `PRUNE = true`). `Net.Server.boot()` **errors** if one is missing |
| `ReplicatedStorage/Packages/ProfileStore` | §3.1 |
| `StarterGui/HUD` | Enabled, `ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`. Money label: TextLabel with `Bind="Money"`, money pill with `CounterTarget="Money"` (+ UIScale `Bump`). Clusters get a UIScale `AutoScale` (+ `TouchSize = 80`) |
| `StarterGui/<Panel>` (`Shop`, `Inventory`, `Settings`, …; no suffix, D14) | `Enabled = false`, DisplayOrder 10, Frame `Panel` with UIScale `Pop`, a button `Close`, ScreenGui attribute `DefaultButton` |
| `StarterGui/Toasts` | DisplayOrder 30, Frame `Stack` (+ UIListLayout) at (0.5, 0.19) top-center (D3) |
| `StarterGui/Fx` | DisplayOrder 25, `ScreenInsets = None`, Enabled (FlyToCounter layer) |
| `ReplicatedStorage/UITemplates/Toast` | Frame + TextLabel `Label` + UIScale `Pop` (+ optional `Accent`) |
| `ReplicatedStorage/UITemplates/FlyIcon` | ImageLabel, AnchorPoint (0.5, 0.5), `Visible = false` |
| `Lighting/PanelBlur`, `Lighting/PanelDim` | BlurEffect Size 0; ColorCorrectionEffect Brightness 0, Saturation 0 |
| `ReplicatedStorage/Assets/Sounds/UI/{Click,Hover,Open,Close,Toast,Error}`, `.../Game/{Coin,Purchase}` | Sound instances with SoundIds (Config/Sounds) |
| Buttons | Every button gets a UIScale `Press` and a `Label`. `Opens="Shop"` opens a screen. `Product="Coins500"` / `Pass="VIP"` makes a Robux button |

The `kit/builders/ui/*.luau` builders ([[House UI Library]]) build a house-style HUD, templates and screens to this contract; `Fx` and the `Lighting` effects are still authored by hand. Missing objects are **boot errors that list every missing path** (Screens, Toasts, FlyToCounter, SoundController). They never create stand-ins.

## 5. Check outside Studio (any agent, any time)
```
python -I -X utf8 kit/tools/check.py                    # EVERYTHING: core + TableKit + builders strict (new + old solver),
                                                        # boot ORDER <-> modules, every spec in tests/run.luau, builders x2
python -I -X utf8 kit/tools/check.py --quick            # the same, new solver only
python -I -X utf8 kit/tools/check.py --game games/<slug>   # kit + a game folder overlaid (tools/spec.py emit output)
python -I -X utf8 tools/oc/luau_ci.py --local           # the pure specs as one bundle (what Open Cloud CI runs)
python -I -X utf8 kit/tools/gen_theme.py --check         # Theme.luau still matches data/tokens.json
```
**How the Roblox globals are handled:** luau-analyze knows neither Roblox nor instance-path requires. So `check.py` copies every file into `kit/.build/<mode>/` (gitignored) and does three things:
1. It rewrites each static `require(<instance path>)` to a relative string require. External `ReplicatedStorage/Packages/ProfileStore` maps to the typed stub.
2. It rewrites `game:GetService("X")` to a typed services record.
3. It inserts **one prelude line** after `--!strict` that binds `game`, `workspace`, `script`, `task`, `warn`, `Enum`, `Instance`, `Color3`, `UDim2`, `TweenInfo`, … and the class types (`Player`, `RemoteEvent`, `GuiButton`, …) from `tests/stubs/Roblox.luau` + `Enum.luau`.

Reported lines are mapped back. The sources stay Studio-ready and untouched. The stubs type only the members the kit uses (add a member there, never an `any` cast in kit code). In test builds the same stubs are a small fake engine (virtual clock, task scheduler, Instances, Players, remotes, MarketplaceService, DataStore, Messaging, Roblox AnalyticsService recorder, in-memory ProfileStore), and `tests/run.luau` runs every spec plus `sim/Server.sim`. `tests/run.luau` is the ONE spec manifest (core, TableKit, Tunables, the sim): `check.py test` fails if a `*.spec.luau` is missing from it, and `tools/oc/luau_ci.py` bundles the same list for Open Cloud.

**Pure specs in Studio** (edit mode, `execute_luau`), after installing `T` + `*.spec` into `ReplicatedStorage/Tests`:
```lua
local T = require(game.ReplicatedStorage.Tests.T)
local list = {}
for _, m in game.ReplicatedStorage.Tests:GetChildren() do
	if m:IsA("ModuleScript") and m.Name:match("%.spec$") then table.insert(list, { name = m.Name, spec = require(m) }) end
end
local passed, failed = T.runAll(list)
return passed .. " checks passed, " .. failed .. " specs failed"
```

## 6. New game from the kit: the 10-minute checklist
1. **Copy** `kit/src` into the new repo (or install with §3). Keep `kit/tests` + `kit/tools` next to it.
2. **Name things:** set `Config/Data.StoreName` (`<Game>Data_v1`, never renamed once live), `Config/Economy.Currency`, and the rename-able funnel beats 3–7 in `Config/Analytics.Funnel`.
3. **Prices and products:** list products and passes in `Config/Products` (keep `Id = 0` until Julian creates them; prices follow [[Decision Register]] D31–D36; only Julian sets prices).
4. **Theme:** if the game has its own palette or tokens, edit `data/tokens.json` in a game copy and run `gen_theme.py`. Never hand-edit `Theme.luau`.
5. **ProfileStore** into `ReplicatedStorage/Packages` (§3.1).
6. **Remotes:** add game remotes to `Shared/Net/Remotes` (or a fragment), run `build_remotes.luau` in Edit mode, then save.
7. **UI:** author HUD, Toasts, Fx, panels, templates, Lighting effects and sounds (§4, or the [[House UI Library]] builders). Screenshot at 667×375, 844×390, 1024×768, 1920×1080 and console (D15).
8. **Genre code:** add the genre service to `Main.server` ORDER (folder paths OK) and its controller to `Main.client` ORDER. Put pure rules in `Shared/` with a spec, and handlers through `Net.Server.on(name, Remotes.X, ...)`. Money goes only through `EconomyService`.
9. **Check:** `check.py` is clean with both solvers and green, and `gen_theme.py --check` passes. In Studio, open the Script Analysis window (the built-in MCP has no analysis tool) with 0 warnings and confirm the server output shows `[Boot] server booted 16 modules ... (0 problems)` (the count is the length of `Main.server` ORDER) and no `[Net] ... has no handler`.
10. **Save, then playtest** (MCP `start_stop_play` or F5; D69). Then walk the first 60 s as a fresh account, watch the Output for `[Analytics] onboarding 1 Joined`, buy a test product (Id 0 is free in Studio), and rejoin to confirm it saved once.

## 7. Extending
- **Service:** create `Services/X.luau` with `Init(self)`/`Start(self)` and add `"X"` to ORDER in `Main.server` in the same commit. Boot warns about any direct child of `Services` that isn't in ORDER.
- **Remote:** add one line to `Remotes.luau` (name, dir, kind, validators, rate/burst), re-run `build_remotes`, save, then connect exactly one `Net.Server.on`. Put the ownership/state rung in `spec.check` or in the handler.
- **Product:** add a `Config/Products.Items` entry. A new Kind needs `PurchaseService.RegisterGrant(kind, grant)` in your service's Init. The grant must be synchronous and go through the money path.
- **Funnel step:** append to `Config/Analytics.Funnel` (reordering needs a `FunnelVersion` bump). Call `AnalyticsService.Funnel(player, step, name)` where it happens. Client-visible steps go in `ClientSteps`.
- **Save field:** add it to `Types.PlayerData` + the `Config/Data` template (Reconcile fills old saves). For a rename or move, add a `Migrations.STEPS[k]` and bump `CURRENT_VERSION` and the template `Version`.

## 8. Known limitations
- **Not run in Studio yet.** The stubs follow the Roblox API reference for the members used, but Studio's real types can differ in edge cases (callback property types, `IsA` refinement). Open Studio's Script Analysis window after installing.
- `luau-analyze` used here (Luau CLI, Oct 2026 build) mis-refines `any` values (`if type(x) == "string" then x:upper()` errors). Kit code reads attributes as `unknown` to avoid it, so prefer that pattern.
- The fake engine is not Roblox. It checks kit logic (ordering, idempotency, ladder), not engine timing, replication or rendering. Client controllers are analyzed but not simulated (`ShopController`, `DataController`'s delta apply: the pure parts, `ShopRules` and `DataDelta`, are spec'd). A spec that raises an error on purpose puts `[expected]` in the message so green output stays clean (`Engine.expectedErrors`).
- Delta replication sends at most 32 changed paths per key per frame (`MAX_PATHS_PER_KEY` in DataService), then the whole key. Remote tables with mixed or sparse keys follow Roblox's serialization rules: keep replicated data as string-keyed dictionaries or dense arrays.
- The generic Shop has no gift flow (the template's Gift button is hidden on Robux rows) and no 2-column grid variant yet.
- `build_remotes` requires a fresh clone of `Shared` to dodge Studio's module cache. If that clone can't be required, it falls back to the cached module and says `cached module` in its summary: then re-open the place and re-run.
- No offline-income service, leaderboards, codes, daily rewards, settings remote or DevLog relay yet. Port them from race-ducks when a game needs them ([[Race Ducks - Reusable Modules]]). `OfflineEarnings` is the pure rule for the first one.
- Group-rank admins aren't supported (AdminList UserIds + the place owner only).
