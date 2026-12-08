---
type: reference
tags: [tech, networking, genre/table-party]
confidence: verified
sources: ["kit/src/ReplicatedStorage/Shared/TableKit/Remotes.luau", "kit/API.md"]
updated: 2026-11-02
---
# TableKit remotes

**TL;DR:** TableKit needs 14 RemoteEvents (7 client to server, 7 server to client). They are declared once, with their validators and rate limits, in the fragment `kit/src/ReplicatedStorage/Shared/TableKit/Remotes.luau`, which is already listed in `FRAGMENTS` of `Shared/Net/Remotes.luau` (next to the game's own fragment, `Shared/Game/Remotes.luau`). Run `kit/tools/build_remotes.luau` in Edit mode so the instances are authored. `TableKit/Tests/KitIntegration.spec` checks the merge.

```lua
-- Shared/Net/Remotes.luau
local FRAGMENTS: { { [string]: RemoteDef } } = {
	require(script.Parent.Parent.TableKit.Remotes),
}
```

## Client to server (all `RemoteEvent`, Net ladder: rate, validators, then server state checks)
| Name | Args (validators) | rate / burst | Server re-checks |
|---|---|---|---|
| `TableQuickMatch` | none | 1 / 3 | not seated; best seat via `MatchCore.chooseSeat`, else queue |
| `TableCancelQueue` | none | 1 / 3 | in the queue |
| `TableLeave` | none | 1 / 3 | seated; mid-match = forfeit, a labelled bot takes the seat |
| `TableSubmitChoice` | `roundId` int 1..2^31, `optionId` string 1..24 | 4 / 6 | seated, phase ACT, current RoundId, first pick, option in the round's mode (else violation) |
| `TableSubmitNumber` | `roundId` int, `value` int 0..100000 | 4 / 6 | as above + the mode's per-seat bound (bid <= your match points) |
| `TablePlayAgain` | none | 1 / 3 | seated, phase RESULTS (rematch vote) |
| `TableReact` | `reactionId` enum of `Config.Reactions.Ids` | 1 / 2 | 1.5 s cooldown; seated, or a spectator within `SpectateRadius` of a table |

Clients never send a table id, seat, price, prize or outcome: the server knows where each player sits.

## Server to client
| Name | Payload | To |
|---|---|---|
| `TableSeated` | `(tableId, seat, info)`; info = playlist, per-mode `displayName`/`input`/`rules`, seatCount, king, rounds, winRule | the seated player |
| `TableUnseated` | `(tableId, reason)`: `leave`, `forfeit`, `afk`, `king`, `king-retire`, `no-rematch`, `died`, `left`, `stood` | that player |
| `TableQueue` | `(state, waited)`: `queued`, `seated`, `cancelled`, `busy` | that player |
| `TableReveal` | `(tableId, roundId, { round, mode, labels, awards, winners, headline, detail, clip, auto, cash })` | everyone (picks are public from the reveal on; spectators see it too). `cash[i]` = the Cash seat i was paid at this reveal (D57) |
| `TableResults` | `(tableId, matchId, { place, matchPoints, roundWins, cash, items, standings, winRule })` | each human still seated at the match end |
| `TablePrivate` | `(tableId, roundId, text, value?)` | one seat only (bluff modes; none of the 3 example modes use it) |
| `TableReaction` | `(tableId, seat, userId, reactionId)`; seat 0 = a spectator | everyone |

## Not remotes (on purpose)
- **Public table state** is attributes on each table's authored `State` Configuration (D23): `Phase`, `EndsAt`, `Round`, `Rounds`, `RoundId`, `MatchId`, `RoundMode`, `RoundModeName`, `Prompt`, `PromptDetail`, `Pot`, `King`, `KingStreak`, `SeatCount`, and per seat `Seat<i>` (UserId, -i for a bot, 0 empty), `SeatName<i>`, `Acted<i>`, `Ready<i>`, `Points<i>`, `Wins<i>`. Hidden picks are never attributes.
- **Sitting** is a Seat (physical sit or its `SitPrompt`), checked on the server: no `RequestSit` remote.
- **Watching** a table is client-only (the `WatchPrompt` moves your own camera).
