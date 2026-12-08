---
type: reference
tags: [tech, genre/table-party, loop, networking, tooling, ui, policy]
confidence: verified
sources: ["kit/src/ReplicatedStorage/Shared/TableKit/", "kit/src/ServerScriptService/Services/TableKit/", "kit/src/StarterPlayer/StarterPlayerScripts/Controllers/TableKit/", "kit/builders/tablekit/", "kit/builders/tools/luau_check.py", "[[Decision Register]]", "[[Game Bible]]", "[[Tech - Round-Based Game Server Pattern]]", "[[Archetype - Table Money Games (Bid, Steal, Auction)]]", "[[Archetype - Table Duel 1v1]]", "[[Archetype - Word Trivia and Guessing Table Games]]"]
updated: 2026-12-01
---
# TableKit

**TL;DR:** TableKit is the reusable seated-round framework for every table, party, duel, trivia and minigame-rotation game. The kit owns seating, Quick Match, labelled bots, timers, the 4 s reveal, the match (best-of-N, rematch vote, King table), payouts and all UI. A **daily concept = one new Mode module (about 150 lines) + a prize set + a theme**. All rules are pure Luau. The match engine runs whole matches with bots in specs outside Studio, and the tables, HUD and screens are authored by idempotent edit-time builders.

**Status (2026-11-02):** TableKit is wired into the core kit and checked as ONE build: `python -I -X utf8 kit/tools/check.py` analyzes core + TableKit + builders strict under both solvers with the kit's typed Roblox stubs, runs every spec listed in `kit/tests/run.luau` (core, TableKit, Tunables, the server sim) and executes every builder twice in a fake DataModel. The remote fragment is merged, the boot ORDER lists the service and controller, the funnel steps are the kit funnel's steps, and `Stats.TableMatchesPlayed` is saved. **Nothing has run inside Studio yet**, so see §9 before you trust it.

Related: [[Decision Register]] (D16–D25) · [[House UI Library]] · [[Starter Kit]] · [[API|kit/API.md]] · [[Genre - Table and Party Games]] · [[Archetype - Table Money Games (Bid, Steal, Auction)]] · [[Archetype - Table Duel 1v1]] · [[Archetype - Word Trivia and Guessing Table Games]] · [[Tech - Round-Based Game Server Pattern]] · [[Studio Build Rules]]

---

## 1. Files
| Where (Studio path = `kit/src/` path) | File | What it is |
|---|---|---|
| `ReplicatedStorage/Shared/TableKit/` | `Types.luau` | **The canonical round-module interface** (§2). Types only. |
| | `StateMachine.luau` | The per-table phase machine. Pure: you pass it the clock and the seat facts. |
| | `MatchCore.luau` | One table's whole match: seats, bots, ledger, picks, reveal, best-of, King, rematch, Cash lines, Quick Match choice. Pure. |
| | `Config.luau` | Every TableKit number (D17 timings, Cash table incl. `PerReveal` (D57), bots, reactions). Data only. |
| | `Rng.luau` | A deterministic PRNG, so specs replay a match exactly. |
| | `Remotes.luau` | The remote fragment merged by `Shared/Net/Remotes` (see `kit/builders/tablekit/REMOTES.md`). |
| | `Tests/StateMachine.spec.luau` | Transitions, D17 numbers, Rng. |
| | `ModeCheck.luau` | The round-module contract as a reusable checker: `ModeCheck.contract({ MyMode }, 200)` (used by `ModeContract.spec` and every game's mode spec). Test helper only. |
| | `Tests/KitIntegration.spec.luau` | TableKit is wired into the core: fragment merged, funnel steps = kit funnel steps (first reveal = `PayoffStep`), `Stats.TableMatchesPlayed`, D17 budget. |
| `ServerScriptService/Services/TableKit/` | `TableKitService.luau` | The Roblox shell: discovery, seating, Quick Match, the remote ladder, attribute publishing, Cash payouts, bot stand-ins. |
| | `ModeRegistry.luau` | One `require` line per live mode. |
| | `Modes/SplitOrSteal.luau` · `SealedBidAuction.luau` · `HigherLower.luau` | Three example modes. |
| | `Modes/_Template.luau` | "Match Up", a complete, spec-tested starting point. Never runs live. |
| | `Tests/*.spec.luau` | `ModeContract` (every mode × 200 seeds), one spec per mode, and `MatchSim` (full matches, incl. D57: first Cash ≤ 30 s in every mode's worst case, reveals + RESULTS = the match total). |
| `StarterPlayer/StarterPlayerScripts/Controllers/TableKit/` | `TableController.luau` | Seat camera and controls, HUD binding, the reveal, results, Quick Match, reactions, spectating, in-world signs, plates and cards. |
| `kit/builders/tablekit/` | `40_tables.luau` · `41_place_tables.luau` · `42_table_hud.luau` · `REMOTES.md` | Authored tables, the lobby and the TableKit screens (§5). |

## 2. Canonical Round Module Interface
This is THE interface for every seated or round-based game in the vault (D16). Notes describe it and link here. They never redefine it. Source of truth: `Shared/TableKit/Types.luau`.

**Vocabulary.** A **round** is one decision and one reveal. A **match** is N rounds (best-of-N, default 3) on one table. A **mode** (round module) holds the rules of one round. A match's **playlist** holds 1 mode (a classic table) or several (a **minigame rotation**, where each round runs the next mode).

```
Round   PROMPT 2 s ─▶ ACT 8–20 s (mode) ─▶ REVEAL 4 s (unskippable) ─▶ SCORE 2 s
Match   COUNTDOWN 3 s ─▶ round 1 … round N (best-of ends early) ─▶ RESULTS + rematch window 5 s ─▶ auto Play Again
Table   WAITING (bot after 10 s; a new player gets one instantly) ─▶ COUNTDOWN when every seat is filled
```

**`Mode`, what you write:**
| Field | Type | Rule |
|---|---|---|
| `id` | string | PascalCase. Must equal the file name and the table's `Playlist` entry. |
| `displayName` | string | Shown on signs and the mode card ("Split or Steal"). |
| `minPlayers`, `maxPlayers` | number | 2..8. Must cover the seat count of every table that runs the mode. |
| `rounds` | number | Recommended N when the mode runs alone. |
| `winRule` | `"points"` \| `"bestOf"`? | Recommended match rule when alone (default `points`). |
| `phases` | `{ ACT: number }` | 8–20 s. PROMPT, REVEAL and SCORE are fixed by the kit. |
| `startingPoints` | number | Match points minted per seat at match start (a budget). 0 for prize modes. |
| `input` | `InputSpec` | `{ kind = "choice", options = { {id, label, variant} } }` (2–4 buttons; variants `Buy`, `Berry`, `Sky`, `Sun`, `Grape`) or `{ kind = "number", min, max, step?, label? }` (BidPad). |
| `rules` | `{string}` | 1–3 lines of at most 6 words each (the first-sit mode card). |
| `setup(ctx)` | → data | Runs once per match, the first time this mode comes up. `ctx = { seatCount, isBot, rng }`. |
| `startRound(state, rng)` | → `RoundPrompt` | The house rolls the prize or question here, **before** anyone acts. Returns public `{ text, detail, pot }`. |
| `act(state, seat, input)` | → `(ok, reason?)` | Validates against the spec **and** the state (for example a bid must be ≤ your points). Records `state.picks[seat]`. A false return is counted as a violation. |
| `botAct(state, seat, rng)` | → `Input` | **Required.** Also used for AFK seats. It must always pass `act` (`ModeContract.spec` checks 200 seeds). |
| `resolve(state)` | → `RoundResult` | **Pure:** no RNG, no mutation, no Instances. Same input, same output. |
| `payout(state)` | → `{number}` | Pure. Final match points per seat (≥ 0), usually `table.clone(state.points)`. |
| `privateInfo(state, seat)` | → `{ text, value? }?` | Optional. Sent only to that seat's player (bluff modes). |
| `extras` | table? | Optional constants for specs and tools (fact bank, prize set). The kit never reads it. |

**`MatchState`, what the kit gives you:** `seatCount, round, rounds, mode, points (the minted ledger), roundWins, picks (hidden, server memory only), data (yours), history (resolved rounds, each tagged .mode)`.

**`RoundResult`, what `resolve` returns** (dense arrays, one entry per seat): `awards` (≥ 0, minted), `spend` (≥ 0, ≤ the seat's points), `picks`, `labels` (what each flipped card shows), `headline` (≤ 3 words; ALL CAPS only for a ≤ 2-word stinger, D12), `detail` (one line), `winners` (round wins, stinger, +N popups), `clip` (an analytics id like `"steal"`).

**`MatchFormat`, per table, built from the table's attributes:** `rounds` (N), `winRule` (`points`: most match points; `bestOf`: most round wins, ends early once nobody can catch up), `playlist`, `order` (`cycle` | `random`), `startingPoints`, `king` (winner stays), `rematch` (`auto` | `vote`).

**StateMachine (`Shared/TableKit/StateMachine.luau`):** `new(durations, rounds)` and `step(machine, facts) -> (effects, changed)`, with at most one transition per call. Facts are `now, humans, bots, seats, allActed, allReady, instantBot, matchDecided`. Effects, in order, are `fillBots, clearBots, startMatch, startRound, openAct, lockPicks, reveal, score, endMatch, abortMatch, playAgain`. Timers are `endsAt` server timestamps. `roundId` increases every round and never resets.

**Minigame Rotation:** set a table's `Playlist = "HigherLower,SplitOrSteal,MatchUp"` and `WinRule = "bestOf"`. Each round runs the next mode (`cycle` continues across matches). Each mode keeps its own `data` for the match, and the shared ledger scores the match. All modes in a playlist must accept the table's seat count.

## 3. The match (lead decision 2026-11-02, D16–D18)
| Concept | Behavior | Where |
|---|---|---|
| Best-of-N | N = `Rounds` attribute, or the mode's `rounds` (default 3 for rotations). `bestOf` ends as soon as the leader has a majority nobody can tie. Placement = round wins, with match points breaking ties. | `MatchCore.decided`, `buildResults` |
| Match cash | **Match points** are minted at `startMatch` (`startingPoints`) and by awards, then destroyed at `endMatch` or `abortMatch` (`t.match = nil`). They never touch saved data. | `MatchCore.apply` |
| Persistent Cash | Match total: 1st 100 · 2nd 50 · 3rd 40 · 4th 30 · shared 1st 70 · 0 points = 30 (participation, never negative) · any bot at the table ×0.5. **D57:** every reveal pays each seated human `Cash.PerReveal` (10; 5 with a bot) of that total until the floor (30 / 15) is paid, so the first reward lands ≤ 30 s after sitting; RESULTS pays the rest. Both go through `EconomyService.AddMoney(player, n, "TableKit:<mode>")`; the reveal's coins fly from the seat chip to the Cash counter. Results card: "Paid at reveals +N", "Total +N Cash". Leavers and bots are never paid. Cash buys cosmetics, idle-collection items and match advantages (luck, information, time, immunity; D21, D38); price the first cosmetic at what 2 reveals pay (≤ 2 matches, D57). | `Config.Cash`, `MatchCore.cashFor`, `MatchCore.revealCashFor` |
| Rematch vote | The 5 s RESULTS window. If every seated human taps Play Again, the next match starts at once. `auto` (default): everyone still seated plays again. `vote`: non-voters stand up. | `MatchCore.ready`, `playAgain` |
| King table | `King = true`: the winner keeps the seat, other humans stand up (`reason = "king"`), the streak counts, and the King retires at 5 wins. If a bot wins, the humans stay. | `playAgain` |
| Bots | Labelled `BOT` plate and the name "Bot Pip". They fill empty seats after **10 s**, or **instantly** for a player's first match. They replace leavers mid-match (the leaver forfeits). They pay 50%. Their think time is 1.5–5 s. | `Config`, `fillBots`, `stand` |
| AFK | A timeout auto-picks with `botAct`. Two timeouts in a row stand the human up (`afk`) and a bot finishes. | `lockPicks` |
| D17 worst case | Sit alone at an empty table → first reveal **ends** ≤ 30 s (10 + 3 + 2 + 11 + 4). Round 1's ACT is capped at `firstActCap` (11 s), and `MatchSim.spec` asserts it for every mode. | `MatchCore.firstActCap` |

## 4. Architecture
```
TableKitService (Roblox shell)                         TableController (client)
  tags TableKitTable / TableKitSeat / TableKitQuickMatch    binds every streamed-in table:
  Seat.Occupant + SitPrompt + Quick Match + pad             State attributes -> Sign, Plates, Cards
  Heartbeat 5 Hz: MatchCore.tick(core, GetServerTimeNow)    seated: Cam<i>, controls off, TableHUD
  events -> State attributes (public)                       TableReveal -> 4 s reveal (cards, CamReveal,
          -> TableReveal to all (after lock)                   stinger, banner, +N); spectators too
          -> Cash + TableResults (each human)               TableResults -> Results screen (rematch)
                    │
     MatchCore (pure) ── StateMachine (pure) ── Mode (pure rules)
```
- **Secrecy:** picks live only in `MatchState.picks` on the server. Clients see `Acted<i> = true` (locked in), never the pick, until `TableReveal`. Fact banks and hidden lot values sit in server-only modules.
- **Remote ladder:** Net rate limit → validators → `MatchCore.submit` (seated, ACT, RoundId, first pick) → `mode.act` (option or budget). Stale or duplicate picks are ignored. A wrong kind or an invalid option counts as `Net.Server.violation`.
- **Quick Match (≤ 10 s):** it seats you immediately at the best table: one with a waiting human first (a counting-down table's bot stands up for you), then a table finishing a match, then the smallest empty table. If every seat is mid-match you join the queue, which retries every tick. A lobby sized per D22 always has a seat (`41_place_tables` refuses smaller lobbies).
- **Reveal (unskippable, everyone):** cards flip on every client that has the table streamed in, and the sign shows the headline. Seated players and watchers also get the camera move to the authored `CamReveal` (FOV 70→58), the grade, the banner and the +N popups. Reduced Motion (player attribute `ReducedMotion`) drops the FOV punch and the grade.
- **Spectators:** the `Watch` prompt uses your own camera and the table's `CamWide`. Spectators get icon reactions only. They never predict or bet (D19).
- **Table talk:** authored icon reactions only (`Laugh, Wow, Cool, Sad, Mad, Love`), with a 1.5 s cooldown and shown over the seat plate or a spectator's head. There is no custom quick-chat, free or sold (D20); players use normal Roblox chat.
- **One loop:** a single Heartbeat on the server and one 4 Hz client loop for timers (Bible 55). The server never sends ticks.

## 5. Build and boot (exact order)
Edit mode, **one `execute_luau` call per file**, never `task.wait`. Save the place after the last one.
1. `kit/builders/ui/10_hud.luau` → `20_templates.luau` → `30_screens.luau` → `31_screens.luau` (see [[House UI Library]]; `00_ui_lib.luau` is optional and builds a style swatch).
2. `kit/builders/tablekit/40_tables.luau`: table templates, bot stand-in, private board, sound placeholders, reveal grade.
3. `kit/builders/tablekit/41_place_tables.luau`: the lobby. Edit `LAYOUT` per concept. The default is 9 Split or Steal 2-seat tables + 2 Higher or Lower 4-seat + 1 Sealed Bid 4-seat = 30 seats for 24 players (D22).
4. `kit/builders/tablekit/42_table_hud.luau`: `TableHUD`, `TableLobby`, `Results`, `UITemplates.TableKit` (needs step 1's `ResultsPanel`).
5. Run `kit/tools/build_remotes.luau` (the TableKit fragment is already in `FRAGMENTS` of `Shared/Net/Remotes.luau`; `REMOTES.md`).
6. Boot ORDER is already set: server `"TableKit/TableKitService"` after the money/data/analytics services, client `"TableKit/TableController"` last. In a place with no TableKit content (no `ServerStorage.TableKit`, no tagged tables, no `ReplicatedStorage.TableKit`) both stay idle, so non-table games keep the same Main scripts.
7. `kit/builders/ui/99_preview.luau` for screenshots (`show`, `phone`, `templates`), then `restore` before saving.

Checks outside Studio: `python -I -X utf8 kit/tools/check.py` (strict analysis with both solvers + every spec + builders executed twice in a fake DataModel; `kit/builders/tools/luau_check.py` is now a shim to it), `python -I -X utf8 kit/tools/check.py --game games/<slug>` for a game folder, and `python kit/builders/tools/sync_ui_lib.py --check` (also checks the library against `data/tokens.json`).

## 6. Add a new Mode in under an hour
1. **(5 min) Pick the decision.** It must be a player decision with a binary reveal: "It's [ruleset] but [twist]" ([[Concept Generation Framework]]). Check §7 first.
2. **(5 min) Copy** `Modes/_Template.luau` to `Modes/<Id>.luau`. Rename `id`, set `displayName`, players, `rounds`, `winRule`, `phases.ACT`, `startingPoints`, `rules` (≤ 3 lines, ≤ 6 words).
3. **(10 min) Input.** For buttons use `kind = "choice"` with 2–4 options and a variant each (`Buy` green, `Berry` red, `Sky`, `Sun`, `Grape`). For a number use `kind = "number"` with `min`/`max`/`label`. `act` validates per seat (a budget, for example) and records `state.picks[seat]`.
4. **(10 min) Round content.** `setup` returns your `data`. `startRound` rolls the prize or question with `rng` and returns `{ text, detail, pot }`. Never put a hidden answer in it.
5. **(10 min) `resolve`, pure.** Read `state.picks`, `state.data` and `state.points`, and return dense `awards`, `spend`, `picks`, `labels`, a ≤ 3-word `headline`, a `detail` line and `winners`. Ties void, so never flip a coin.
6. **(5 min) `botAct`.** Use only public information plus a skill chance (for example 65% right). It must always pass `act`.
7. **(10 min) Spec.** Copy `Tests/SplitOrSteal.spec.luau`, and end it with `ModeCheck.contract({ Mode }, 200)` (the full canonical contract). A kit mode also goes in the `MODES` list of `ModeContract.spec.luau` and in `kit/tests/run.luau`; a game's mode lives in `games/<slug>/src/...` (worked example: `games/bid-or-steal/`). Run `python -I -X utf8 kit/tools/check.py [--game games/<slug>]` until it is GREEN.
8. **(2 min) Register:** add one line to `ModeRegistry.luau` and set the tables' `Playlist` in `41_place_tables.luau` `LAYOUT`.
9. **(3 min) Theme:** swap the prize set (`extras`), the table colors and the header hue. Re-run builders 41 and 42. In Studio: save, F5, play a match against a bot, and screenshot the reveal.

## 6b. Remotes (canonical names, D24)
The fragment `Shared/TableKit/Remotes.luau` is canonical; notes use these names. Details and validators: `kit/builders/tablekit/REMOTES.md`.

| Purpose | Name | Dir |
|---|---|---|
| Sit | none: a Seat + its `SitPrompt`, checked on the server (no `RequestSit` remote) | — |
| Quick Match / leave the queue | `TableQuickMatch` · `TableCancelQueue` | to server |
| Leave the table (1 s hold) | `TableLeave` | to server |
| Submit a pick (choice / number) | `TableSubmitChoice(roundId, optionId)` · `TableSubmitNumber(roundId, value)` | to server |
| Rematch vote | `TablePlayAgain` | to server |
| Icon reaction | `TableReact(reactionId)` → broadcast `TableReaction` | both |
| Seat / queue facts | `TableSeated` · `TableUnseated` · `TableQueue` | to client |
| Reveal, results, private card | `TableReveal` · `TableResults` · `TablePrivate` | to client |
| Reserved (not built) | `TableSubmitAnswer` (free text, filtered) · `TableSubmitVote` (judge vote) · `TableSubmitInput` (minigame input) | to server |

## 7. Policy rules (enforced in code where possible)
- **No casino words or props:** no chips, slots, roulette, bet, wager, jackpot, casino, gamble, poker or blackjack. `ModeContract.spec` scans every player-facing string. The money is called "points", "prize" or "Cash".
- **Never stake saved currency.** Stakes are match points minted per match and destroyed after it. Persistent Cash comes only from playing matches (each reveal + RESULTS, D57; never negative). Persistent Cash and Robux **may** buy match advantages (luck, peeks, immunity, extra time, vote weight) under the pay-to-win ruling (D21, D34, D38); match points themselves are never sold or staked (gambling policy, a Roblox platform rule).
- **Decisions decide winners.** The house rolls a prize, question or lot value **before** anyone acts, and it is never re-rolled based on who won. Ties void.
- **Bots are labelled** (BOT plate, "Bot " name) and never shown as players. They pay 50%.
- **Spectators watch and react with icons.** They never predict, vote with value or bet (D19). There is no custom chat system (D20).
- **The reveal is 4 s and unskippable** for everyone. The Leave button needs a 1 s hold. Movement and jump are off while seated. Decision buttons are ≥ 80 px at the reference size (D4).
- **Free text:** none in the three example modes. A word mode must filter every displayed answer (Bible 56b).

## 8. Daily concept → playable checklist
- [ ] Concept scored ≥ 75 ([[Concept Scoring Rubric]]). Mechanic = a mode from §2. Big moment = one binary reveal.
- [ ] `Modes/<Id>.luau` + spec written. `kit/tools/check.py --game games/<slug>` GREEN (both solvers, specs, builders). The game spec passes `tools/spec.py validate` and `policy` ([[Tech - Game Spec Manifest]]).
- [ ] `ModeRegistry` line added. `LAYOUT` Playlist/King/Rounds set. Seats ≥ ceil(1.25 × max players) (D22).
- [ ] Theme: prize set, table/chair colors, header hue, the sign's mode name. Sounds: SoundIds set on `ReplicatedStorage.TableKit.Sounds` (`Drumroll`, `Thunk`, `Flip`, `StingerGood`, `StingerBad`, `PointsPop`).
- [ ] Builders run in order (§5) and the place saved. `luau-analyze --mode=strict` is clean on TableKit scripts.
- [ ] F5 solo: Quick Match seats you, a bot sits within 10 s (instantly on a fresh account), round 1 reveal by 30 s with +Cash (D57), results with "Bot at table x0.5" and "Paid at reveals", and Play Again works.
- [ ] Studio Test with 2 players: no bot. Leave mid-match → forfeit and a bot finishes. Spectator sees the reveal and can react.
- [ ] Screenshots at 667×375, 844×390, 1024×768, 1920×1080, plus console (D15).
- [ ] Icon/thumbnail: two avatars across the table, opposite emotions, ≤ 2 words (D27).

## 9. Limitations (honest)
- **Not run in Studio.** Builders were executed against a fake DataModel that checks structure, nil access, ColorSequences, hex colors, TextSize ≤ 100, instance counts and idempotency. It does not check every property name or render anything. The first Studio run may still hit a wrong property; fix it in the builder and re-run.
- The typed stubs (`kit/tests/stubs/Roblox.luau`, `Enum.luau`) cover the API the kit uses, but the analyzer can't do Roblox's `IsA` refinement, so code casts after an `IsA` check (`inst :: Model`). `Instance.new` returns `any` there (builders set class-specific properties).
- Sounds have empty SoundIds. The Robux glyph `\u{E002}` on prices needs a visual check. Icons are shape-art placeholders until real art is uploaded.
- "New player" (instant bot) = saved `Stats.TableMatchesPlayed` is 0 (mirrored to the player attribute on load) and no match finished this session. The stat is additive (Reconcile fills it), no migration step.
- `Config.Funnel` holds step NUMBERS of the kit's one onboarding funnel; the names come from `Config/Analytics` (a table game renames steps 3–6 there; `tools/spec.py emit` does it). The BidPad caption is the mode's `input.label`, and the pad starts at `input.min` (Bid or Steal's 0 = Steal, so a quick Submit steals: watch it in playtests).
- Not built yet: chair skins/ChairService, a per-player "split rate" reputation, collection/idle meta, cross-server matchmaking, and a word-entry mode with text filtering.
