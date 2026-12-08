---
type: reference
tags: [tech, networking, data, economy, analytics, tooling]
confidence: verified
sources: ["kit/src/", "kit/tests/sim/Server.sim.luau", "[[Tech - Starter Template Spec]]", "[[Tech - Remote Registry Code (Luau)]]", "_source-repos/race-ducks/src/"]
updated: 2026-12-01
---
# Starter Kit - Public API (contract)

**TL;DR:** The exact names and signatures that other code (TableKit, builders, genre services) may rely on. Everything listed here is stable and covered by `kit/tools/check.py` (strict analysis with both solvers, plus specs). Anything not listed is internal. Paths are Studio paths, and `kit/src/` mirrors the same tree. Install guide and module index: [[Starter Kit]].

## 0. Conventions
- Every file starts with `--!strict` and has zero `luau-analyze` warnings. Use `task.*` only, never `wait()`/`spawn()`/`delay()`. Never `InvokeClient`. No runtime `Instance.new` for UI or world.
- **Service/Controller module shape:** a table with `Init: (self) -> ()` and `Start: (self) -> ()`. `Main` calls `module:Init()` on every module in `ORDER`, then `module:Start()`, each in `pcall` (`Shared/Boot`). `Init` must not yield. `Start` may yield.
- **ORDER:** an entry can be a folder path. `"TableKit/TableKitService"` means `Services.TableKit.TableKitService` (already in the kit's server ORDER; `"TableKit/TableController"` in the client ORDER). Folders are namespaces: only ModuleScripts that are **direct** children of `Services`/`Controllers` get the "not in ORDER" boot warning, so modes, helpers and specs inside folders are never mistaken for services.
- **Requires** use instance paths (Julian's style): `require(ReplicatedStorage.Shared.Util.Signal)`, `require(script.Parent.DataService)`, or `:WaitForChild("X")` chains. They must be static paths from a `game:GetService` local, `script`, or a local alias of those, because `check.py` maps them to files. A dynamic `pcall(require, inst)` is allowed but isn't followed.
- Player attributes the kit sets: `Pass_<Key>` (owned passes), `PayoffSeen` (first core payoff logged), `Returning` (not the first join), `IsAdmin` (display only). ReplicatedStorage attributes: `Flag_<Name>` (live flags, display only).

## 1. Net (`ReplicatedStorage/Shared/Net/Net.luau`)
```lua
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

export type Validator = (value: unknown) -> (boolean, string?)   -- (ok, reason for the server log)
export type Spec = {
	args: { Validator },          -- one validator per argument, in order; extra args are rejected
	rate: number?,                -- tokens refilled per second (default Config/Net.DefaultRate = 4)
	burst: number?,               -- bucket size (default Config/Net.DefaultBurst = 8)
	check: ((player: Player, ...any) -> (boolean, string?))?, -- ownership/state rung; false = ignored, not punished
	beforeLoad: boolean?,         -- true = allowed before the player's profile has loaded
}

Net.Server.on(name: string, spec: Spec | Remotes.RemoteDef, handler: (player: Player, ...any) -> ())
Net.Server.handle(name: string, spec: Spec | Remotes.RemoteDef, handler: (player: Player, ...any) -> (boolean, any)) -- RemoteFunction, client -> server only
Net.Server.fire(player: Player, name: string, ...any)
Net.Server.fireAll(name: string, ...any)
Net.Server.fireList(players: { Player }, name: string, ...any)
Net.Server.violation(player: Player, reason: string)  -- count a definite cheat you detected inside a handler
Net.Server.setReadyCheck(fn: (Player) -> boolean)    -- DataService installs "profile loaded"
Net.Server.boot()       -- Main.server calls it first; ERRORS if an authored remote is missing or the wrong class
Net.Client.fire(name: string, ...any)
Net.Client.invoke(name: string, ...any): (boolean, any)  -- RemoteFunction, yields
Net.Client.on(name: string, fn: (...any) -> ()): RBXScriptConnection
```
**The ladder for every client -> server message, in order:** registered name -> token bucket (per player, per remote; at most 1 violation/s per remote) -> profile loaded (unless `beforeLoad`) -> argument count -> each validator (type, finite, length, range) -> `spec.check` (ownership/state) -> handler in `pcall`. Bad arguments and rate-limit hits count as violations, and `Config/Net.KickAfter` (25) violations inside `WindowSeconds` (60) kick. A `check` that returns false is ignored, not punished, because stale clicks from lag look the same. Wrong direction or unknown names are programmer errors and raise immediately.

**Recommended call:** pass the registry entry as the spec, so the registry stays the single source of truth:
```lua
Net.Server.on("RequestPurchase", Remotes.RequestPurchase, function(player: Player, key: string) ... end)
```
An inline spec also works. If the registry entry has its own `args` and you pass a different table, Net warns once.

## 2. Remote registry (`ReplicatedStorage/Shared/Net/Remotes.luau`)
This is the single list of remote names. The instances are **authored** under `ReplicatedStorage.Remotes` by `kit/tools/build_remotes.luau` (Edit mode, then save). Nothing creates remotes at runtime.
```lua
export type RemoteDef = {
	dir: "ToServer" | "ToClient",
	kind: "Event" | "Unreliable" | "Function",   -- RemoteEvent / UnreliableRemoteEvent / RemoteFunction
	args: { Validator }?, rate: number?, burst: number?,
	check: ((Player, ...any) -> (boolean, string?))?, beforeLoad: boolean?,
	note: string?,                                -- argument list for humans
}
```
**Genre kits and games add remotes in a fragment** that returns `{ [name]: RemoteDef }`, listed with one **relative** line in `FRAGMENTS` of `Remotes.luau`. The kit lists `TableKit.Remotes` and `Game.Remotes` (`Shared/Game/Remotes.luau`, empty in the kit; a game replaces it, `tools/spec.py emit` writes it from `game.spec.json`). Duplicate names error at require time. Requires are relative so that the builder's fresh clone of `Shared` picks up edits made in the same Studio session. Naming: requests are Verb + Noun, prefixed by the kit area where useful (`TableQuickMatch`, `TableSubmitChoice`, `RequestDailyClaim`), and pushes are facts (`TableResults`).

Core remotes: `DataSnapshot`, `DataChanged`, `Notify(text, kind)`, `PurchaseGranted(key, name)`, `ServerClosing` (ToClient), and `RequestPurchase(productKey)`, `ReportStep(step)`, `AdminCommand(cmd, a?, b?)` (ToServer).

## 3. Validators (`ReplicatedStorage/Shared/Util/Validate.luau`)
```lua
Validate.number({ min = 1, max = 4, integer = true })  -- finite only (NaN/inf rejected)
Validate.string({ maxLen = 32, minLen = 1 })           -- also rejects invalid UTF-8
Validate.enum({ "Rock", "Paper", "Scissors" })         -- the value must be one of the list
Validate.boolean()
Validate.optional(v)   Validate.array(v, maxLen)   Validate.keyOf(tbl)   Validate.instance("BasePart")   Validate.vector3(maxMagnitude)
-- plain predicates (race-ducks compatible): Validate.finite(x), Validate.int(x, min, max), Validate.str(x, maxLen)
```

## 4. Data (`ServerScriptService/Services/DataService.luau`)
```lua
export type Data = Types.PlayerData   -- schema: ReplicatedStorage/Shared/Types.luau; template: Shared/Config/Data.luau
DataService.Get(player: Player): Data?
DataService.OnLoaded(fn: (player: Player, data: Data) -> ()): Signal.Connection   -- also runs (deferred) for players already loaded
DataService.OnReleasing(fn: (player: Player, data: Data) -> ()): Signal.Connection -- write last state before the final save; don't yield
DataService.Replicate(player: Player, key: string)   -- send one top-level key in Config/Data.ReplicatedKeys to its owner
DataService.SaveNow(player: Player, confirm: ((saved: any) -> boolean)?): boolean -- yields until a confirmed save
DataService.IsLoaded(player: Player): boolean
DataService.LastSeenAtJoin(player: Player): number   -- for Shared/OfflineEarnings
DataService.LastSessionAtJoin(player: Player): number -- last session's length, for the D37 half-session cap
DataService.IsMock(player: Player): boolean
```
`Stats.TableMatchesPlayed` (saved, additive) counts finished TableKit matches; TableKitService mirrors it to the player attribute `TableMatchesPlayed`.
ProfileStore (MadStudioRoblox, MIT) is **not vendored**. Insert it at `ReplicatedStorage/Packages/ProfileStore`. A failed load kicks the player and never writes. Migrations (`Shared/Migrations`) run on a copy after Reconcile.

## 5. Economy (`ServerScriptService/Services/EconomyService.luau`): the only money path
```lua
EconomyService.AddMoney(player: Player, amount: number, reason: string): number  -- amount actually added (floored, capped); 0 = refused
EconomyService.SpendMoney(player: Player, amount: number, reason: string): boolean -- check + deduct with no yield between (cost rounded up)
EconomyService.GetMoney(player: Player): number
EconomyService.OnChanged(fn: (player: Player, balance: number, delta: number, reason: string) -> ()): Signal.Connection
```
`reason` (1–64 chars) drives analytics. `"Robux:<Key>"` maps to IAP, `"Shop:<Item>"` maps to Shop with that SKU, other reasons follow `Config/Economy.Reasons`, and anything unlisted is Gameplay with the reason as SKU. Table-game match points are NOT money: keep them inside the round (Bible 41b-i).

## 6. Analytics (`ServerScriptService/Services/AnalyticsService.luau`)
```lua
AnalyticsService.Funnel(player: Player, step: number, name: string)   -- onboarding: once per ACCOUNT (saved in the profile)
AnalyticsService.Economy(player: Player, flow: "Source" | "Sink", currency: string, amount: number, balance: number, txType: string, sku: string?)
AnalyticsService.RecurringFunnel(player: Player, funnel: string, sessionId: string, step: number, name: string, fields: Variants.Fields?)
AnalyticsService.Custom(player: Player, name: string, value: number?, fields: Variants.Fields?)  -- fields = your CustomField01/02
```
Every event also carries the player's A/B tag in `CustomField03` when a running test claims its channel (below).
Every call is pcall-wrapped and paced under 120 + 20 × CCU requests/min (an 80% share of a per-server slice). Studio prints instead of sending. Economy events are summed and flushed every 30 s. Steps live in `Config/Analytics.Funnel`. Logging `PayoffStep` sets `PayoffSeen`. Clients may only report `ClientSteps` (the `ReportStep` remote).

## 6b. A/B tests (`ReplicatedStorage/Shared/Variants.luau`, `Config/Variants.luau`)
```lua
Variants.Get(player: Player, test: string): string          -- server; the arm, at the moment the player reaches it (yields once for "experiment" tests)
Variants.Is(player: Player, test: string, arm: string): boolean
Variants.ClientGet(test: string): string?                    -- client; from the Variant_<Test> attribute (display only)
Variants.Override(test: string, arm: string?)                -- Studio only: force an arm for screenshots/QA
Variants.OnExposed(fn: (player: Player, test: string, arm: string) -> ()): Signal.Connection
Variants.Fields(player: Player, channel: string, extra: Fields?): Fields?   -- AnalyticsService uses it; never enrolls
Variants.EnrollChannel(player: Player, channel: string)     -- AnalyticsService: "Onboarding" before step 1
Variants.Problems(): { string }                              -- LiveGuard prints these at boot
```
A test is `{Status, Backend = "local" | "experiment", Arms (control first; Dropped), Tags, Rollout?, Salt?, Key?, Winner?, Hypothesis, Goal}`. "local" arms come from a hash of (test, salt, UserId): the same arm on every server and session, and `tools/ab_calc.py assign` reproduces it. "experiment" arms come from `Tunables.Get(player, Key)` (Roblox Experiments); a `Dropped` arm still gets the control, untagged, for both backends. The first enrolled `Get` sets `Variant_<Test>` and logs one `VariantExposure` custom event. Method: [[Loops - Experiment Playbook]].

## 7. Purchases, passes, flags, admin
```lua
PurchaseService.RegisterGrant(kind: string, grant: (player: Player, data: Data, def: Products.Product, purchaseId: string) -> boolean)
PurchaseService.Prompt(player: Player, key: string)            -- server checks (flags, one-time, policy, Id), then the Robux prompt
PurchaseService.IsPaidRandomRestricted(player: Player): boolean -- PolicyService paid-random check; fails closed live
PassService.Owns(player: Player, key: string): boolean         -- = Player attribute Pass_<Key>
PassService.IsTrial(player: Player, key: string): boolean      -- free trial (Active, not Owned): attribute PassTrial_<Key>
PassService.OnGranted(fn: (player: Player, key: string, trial: boolean) -> ()): Signal.Connection  -- skip permanent grants when trial; fires again with trial=false when a trial converts or unknown ownership is confirmed
FlagService.On(name: string): boolean;  FlagService.Set(name: string, on: boolean, by: string): boolean
FlagService.OnChanged(fn: (name: string, on: boolean) -> ()): Signal.Connection
AdminService.IsAdmin(player: Player): boolean                  -- AdminList + place owner; everyone in Studio
LiveGuard.Audit(): { string }                                  -- what would be wrong on a live server
```
Grants run synchronously (no yields). They mutate only `data` or call `EconomyService`, and return `false` for "nothing to apply". `Kind = "Currency"` is registered by the kit. `PurchaseGranted` reaches the buyer only after the save holding the PurchaseId is confirmed. A retry never grants twice.

## 8. Client controllers (`StarterPlayer/StarterPlayerScripts/Controllers`)
```lua
DataController.Get(key: string): any;  DataController.IsLoaded(): boolean;  DataController.OnChanged(key: string, fn: (value: any) -> ()): Signal.Connection;  DataController.OnLoaded(fn)
UIController.inputMode(): "Touch" | "Gamepad" | "KeyboardAndMouse";  UIController.refresh();  UIController.OnInputChanged(fn)
ButtonFx.bind(button: GuiButton): boolean;  ButtonFx.setBlocked(button: GuiButton, blocked: boolean)
Screens.open(name: string); Screens.close(name: string); Screens.toggle(name: string); Screens.isOpen(name: string): boolean
Screens.current(): string?;  Screens.OnOpened(fn);  Screens.OnClosed(fn)
Toasts.show(text: string, kind: ("Info" | "Good" | "Bad" | "Reward")?)
SoundController.play(name: string)                              -- names from Config/Sounds
CountUp.run(label: TextLabel, from: number, to: number, format: ((number) -> string)?)
FlyToCounter.fly(fromGui: GuiObject, counter: string, count: number?)
PopupGate.request(source: string, show: () -> ()): boolean;  PopupGate.markPayoff();  PopupGate.setBusy(seconds: number)
ShopController.select(tab: string); ShopController.current(): string?; ShopController.refresh()
ShopController.registerTab(tab: string, fill: (list: Instance) -> (), label: string?); ShopController.setHeader(text: string?); ShopController.setOdds(onOpen: (() -> ())?)
ShopController.OnTabChanged(fn: (tab: string) -> ()): Signal.Connection
```
**UI name contract** (authored in Studio, never created by code): `Panel` + UIScale `Pop`, UIScale `Press`, `Label`, `Close`, UIScale `AutoScale` (holder attributes `ScaleMult`, `TouchSize`, `Hud`), attribute `Opens="<ScreenGui>"`, ScreenGui attribute `DefaultButton="<ButtonName>"` (or a button named `DefaultButton`), ScreenGui attribute `NoBlur`. ScreenGuis have no suffix (`HUD`, `Shop`, `Toasts`, `Fx`, ...: Decision Register D14). Required objects: `Lighting.PanelBlur`, `Lighting.PanelDim`, `ReplicatedStorage/UITemplates/{Toast, FlyIcon}`, `PlayerGui.Toasts.Stack`, `PlayerGui.Fx`, and every sound path in `Config/Sounds` under `ReplicatedStorage/Assets/Sounds`. Kit extensions: TextLabel attribute `Bind="<DataKey>"` (+ optional `Format`), GuiObject attribute `CounterTarget="<Key>"` (+ optional UIScale `Bump`), button attribute `Product="<Key>"` / `Pass="<Key>"`.

## 9. Pure shared modules (all spec'd in `kit/tests`)
`Util/{Format, RateLimiter, Signal, Trove, Validate, IncomePrice}`, `Boot`, `Migrations`, `EconomyRules`, `ReceiptRing`, `FlagRules`, `AnalyticsRules`, `LiveGuardRules`, `OfflineEarnings`, `Net/Ladder`, `DataDelta`, `UI/{ScaleMath, PopupRules, ToastQueue, MotionMath, ShopRules}`. Spec format: `return function(t: T.Context) ... end` with `t.ok / t.eq / t.near / t.throws` (`tests/T.luau`).
