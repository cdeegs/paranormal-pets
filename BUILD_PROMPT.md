<!-- Paranormal Pets build prompt v1.0 (Charlie & Julian, 2026-12-07), converted from the .docx. Paste sections 1 to 9 into each build session. -->

Small MVP, weekly batches, schedule. Paste this into Claude Code at the
start of every build session.

Charlie Deegan & Julian \| v1.0 \| December 7, 2026

# How to Use This

-   Paste the whole prompt (sections 1 to 9) into Claude Code with the
    Roblox Studio MCP connected. Then say which batch you\'re on, like
    \"Start Batch 3.\"

-   Claude builds **one batch per session**. Then it stops and gives you
    a report. You test, and you decide whether to move on.

-   Keep a file called STATUS.md in the project. Claude reads it at the
    start of every session and updates it at the end. That\'s how it
    remembers where you left off.

-   New ideas go in the Parking Lot (section 8), not into the current
    batch.

# 1. Your Role

You are helping two student developers (Charlie and Julian) build a
Roblox game called **Paranormal Pets**. Work like a careful senior
Roblox engineer. Build in small batches, keep the code clean and simple,
and never grow the scope on your own.

# 2. The Game in One Paragraph

Paranormal Pets is an all-ages co-op extraction game. Players are blocky
animals who sneak into a haunted house in squads of up to 4. They grab
spooky-cute creatures and relics **in their mouths** and carry them back
to the van before the Lamplighter catches them. Relics sell for coins.
Every creature you bring home unlocks as a **Form**, a skin you can
wear. Getting caught turns you into a ghost who can still help. The
squad shares one payout.

# 3. Rules You Always Follow

## 3.1 Working Rules

1.  **One batch at a time.** Only build what the current batch lists. If
    something outside the batch seems needed, ask first.

2.  **Read STATUS.md first** at the start of every session. **Update
    STATUS.md and CHANGELOG.md** at the end.

3.  **Stop at the end of the batch** and write the Batch Report (section
    7). Don\'t start the next batch until we say so.

4.  **Keep sessions small.** If a batch looks bigger than about 8 hours
    of work, split it into parts A and B and tell us.

5.  **Explain things simply.** We\'re learning. Use plain words, and add
    a short comment above every function.

6.  **Don\'t rewrite working code** from an earlier batch unless the
    batch says to, or you tell us why first.

## 3.2 Technical Rules

-   **The client asks and the server decides.** The client only sends
    what the player wants to do. The server owns who\'s carrying what,
    every coin, every unlock and every catch.

-   Validate and rate-limit every RemoteEvent. Never trust a number the
    client sends without clamping it.

-   All tunable numbers (speeds, weights, prices, timers) go in
    ReplicatedStorage/Config modules, never hard-coded.

-   Save data uses ProfileStore with session locking. Save on every
    bank, not just at the end of a run.

-   Don\'t name anything \"RunService\", because that\'s a built-in
    Roblox service. The run manager is called ExpeditionService.

-   It has to run smoothly on a mid-range phone. Visual effects run on
    the client only.

## 3.3 Art Rules

-   Everything is **blocky**: rounded boxes with a few cut-outs. We make
    models with **Forma** (a Rust modeling tool with an MCP server) and
    import them as .glb or .obj.

-   Every animal is built from **separate named parts**: Body, Head,
    Jaw, Leg_FL, Leg_FR, Leg_BL, Leg_BR and Tail. Export them as
    separate files, or name them clearly. Set pivots at the joints in
    Studio.

-   Rigging uses **Motor6D joints in Studio**, not Blender. The Jaw is
    its own part with a MouthAttachment.

-   Forma has no textures yet. Color parts in Studio and use decals for
    faces.

-   Until the art batch, use plain gray placeholder parts.

## 3.4 All-Ages Rules

-   No blood, no gore, no death animations. Getting caught is a \"poof\"
    into a ghost.

-   No loud jump scares. Tension comes from music, light and footsteps.

-   Flashing effects stay under 3 flashes per second, and there\'s a
    Reduce Flashing setting.

-   No custom text that other players can see. Use Roblox\'s built-in
    filtered chat only.

# 4. The MVP (Kept Small on Purpose)

The MVP has one job: **prove that carrying and tossing creatures with
your mouth is fun.** Everything else is there only to support that.

## 4.1 In the MVP

-   1 server = 1 squad (up to 4 players). The hub is just a small yard
    with the van.

-   1 animal: the Dog

-   1 small haunted house: one floor, about 6 rooms

-   1 monster: the Lamplighter

-   4 creatures: Sheet Pup (Common), Moth Bunny (Rare), Pumpkin Hound
    (Epic) and GL1TCH Kitten (Secret)

-   Relics to sell, a shared squad pool, a results screen

-   Simple Ghost Mode: you can float around and ping things. No revive
    yet.

-   Forms unlock and equip, plus a basic Collection Book

-   Saving data

## 4.2 Not in the MVP (Later Phases)

-   Upgrades kiosk, other animals, collars, harness

-   Big hub, Dens, public matchmaking, reserved servers

-   Zones 2 to 4, Night Goal bonus, Spirit Lantern revive

-   Daily or weekly goals, events, monetization

# 5. The Four Fixes Built Into the Plan

These come from the honest rating of the idea (72 out of 100). Each fix
lands in a specific batch.

  -----------------------------------------------------------------------
  **Weak spot**        **The fix**                       **Where it
                                                         lands**
  -------------------- --------------------------------- ----------------
  Everything depends   Build carrying first, then pass a Batches 1 to 3,
  on carrying feeling  **Feel Gate**: a real phone       then the Feel
  good                 playtest with clear pass/fail     Gate
                       checks. If it fails, we fix the   
                       feel before building anything     
                       else.                             

  Skins are a weak     Make Forms exciting: a big \"New  Batch 7 (basic),
  reward               Form!\" moment, a Collection Book Phase 2 (sets
                       with set rewards, a unique bark   and shine)
                       sound and idle animation per      
                       Form, and rarity shine that other 
                       players can see.                  

  Not much reason to   Add daily Night Contracts (3      Phase 2 and 3
  come back            small goals), weekly Weird Nights 
                       (a fun rule change, like Fog      
                       Night or Double Glitch), a        
                       cosmetic login streak, and a new  
                       creature every month.             

  Small team, big list Weekly batches with a clear       Every batch
                       \"done when\" list, a Parking Lot 
                       for new ideas, and a hard stop at 
                       the end of every batch.           
  -----------------------------------------------------------------------

# 6. Batch Plan & Schedule

This assumes about 6 to 10 hours of work a week. Winter break (Dec 14 to
late January) is the big push. The dates are targets, not deadlines. If
a batch slips, push everything after it back. Don\'t squeeze batches
together.

## 6.1 Phase 1: MVP (11 Batches)

  ----------------------------------------------------------------------------
  **Batch**     **Week    **What gets built**           **Done when**
                of**                                    
  ------------- --------- ----------------------------- ----------------------
  0\. Setup     Dec 10    Folder layout, empty          Project opens with no
                          services, Config modules,     errors, and the test
                          Remotes, STATUS.md, a Git     dog stands in Studio
                          repo. Forma test: one blocky  with correct pivots.
                          dog with a separate Jaw,      
                          imported into Studio.         

  1\. Dog       Dec 14    Walk, sprint, jump, stamina   You can run around a
  controller              bar, bark (sound only),       flat test map on a
                          third-person camera. Phone    phone, and it feels
                          and PC controls.              smooth.

  2\. Grab &    Dec 21    Server-checked grab and drop. Items dangle and swing
  dangle                  The item hangs from the Jaw   naturally, and the
                          with a BallSocketConstraint.  server rejects grabs
                          Weight classes slow you down. that are too far away
                          A full mouth blocks barking   or too fast.
                          and grabbing.                 

  3\. Toss,     Dec 28    Charged toss, catching        Two players can do a
  catch & panic           mid-air, dropped creatures    toss relay across a
                          run back toward their room,   room.
                          loud creatures make noise.    

  FEEL GATE     Jan 4     Playtest with 3 or more       Most testers say
                          friends on phones. No new     carrying and tossing
                          code this week, only feel     are fun, with no lag
                          tuning.                       complaints. If not,
                                                        repeat batches 2 and 3
                                                        until it passes.

  4\. House &   Jan 11    Graybox house (one floor, 6   A squad can grab
  banking                 rooms), creature and relic    things, bank them at
                          spawn points, a van bank      the van, and see the
                          zone, the shared squad pool,  pool go up.
                          the Dawn timer.               

  5\.           Jan 18 (2 State machine: Patrol,        He hears a bark and
  Lamplighter   weeks)    Investigate, Chase, Search,   comes to check, chases
  AI                      Catch. Vision cone, hearing   you, and loses you if
                          noise, pathfinding.           you break line of
                                                        sight.

  6\. Ghost &   Feb 1     Caught players become ghosts  A full run from start
  results                 who can float and ping. The   to results works with
                          run ends when the timer runs  4 players.
                          out or everyone is a ghost.   
                          Results screen with an even   
                          coin split.                   

  7\. Forms &   Feb 8     Banked creatures unlock as    Unlocks and coins
  save data               Forms for the whole squad.    survive leaving and
                          Equip screen, basic           rejoining.
                          Collection Book, a big \"New  
                          Form!\" pop-up, ProfileStore  
                          saving.                       

  8\. GL1TCH    Feb 15    Grabbing the Secret locks the The event works start
  event                   exits, opens a glitch portal  to finish, and the
                          with a 45-second timer, and   setting turns off all
                          makes the Lamplighter faster. flashing.
                          Reduce Flashing setting.      

  9\. Art &     Feb 22    Forma models for the dog, the No gray boxes left,
  sound                   4 creatures, the Lamplighter  and the game is
                          and house props. Music,       scary-cute, not
                          footsteps, barks, the         scary-scary.
                          \"poof\" effect.              

  10\. Polish & Mar 1     Tune the numbers, fix bugs,   The MVP Done list in
  exploit tests           run exploit tests             6.3 passes.
                          (teleporting items, spamming  
                          remotes, speed hacks).        
  ----------------------------------------------------------------------------

## 6.2 After the MVP

  -------------------------------------------------------------------------
  **Phase**       **Target**   **Batches (one per week)**
  --------------- ------------ --------------------------------------------
  Phase 2:        March to     11\. Jaw + Speed upgrade kiosk \| 12. Night
  Reasons to Come mid-April    Contracts (3 daily goals) \| 13. Collection
  Back                         Book sets + rarity shine + per-Form bark and
                               idle \| 14. Night Goal bonus + Spirit
                               Lantern revive \| 15. Weird Nights weekly
                               modifier \| 16. Cosmetic login streak

  Phase 3: Bigger May to June  17\. Hub town + Dens \| 18. Squad queue +
  World                        reserved servers \| 19 and 20. Zone 2:
                               Fogmire Cabins + Headlamp collar + Bog
                               Lurker \| 21. Fox (vent crawling) \| 22.
                               Fair monetization (cosmetics, passes)

  Phase 4: Live   Summer 2027  One new creature a month, one new zone or
  Game            on           event per season, more animals, tuning based
                               on player data
  -------------------------------------------------------------------------

## 6.3 MVP Done List

-   A squad of 4 can play a full run on phones without lag spikes.

-   Exploit tests fail: items can\'t be teleported to the van, remote
    spam is blocked, and speed hacks get caught.

-   At least half of first-time testers name the toss relay or the
    GL1TCH escape as their favorite part.

-   Nothing in the game would be rated above Mild.

# 7. Batch Report (Write This at the End of Every Batch)

BATCH REPORT - Batch #: \<name\>

Built: \<what got done, in plain words\>

Files: \<files added or changed\>

How to test: \<3 to 6 steps we can follow in Studio\>

Known issues: \<bugs or rough spots\>

Not done: \<anything from the batch that slipped, and why\>

Parking Lot: \<ideas that came up but are out of scope\>

Next batch: \<the next batch name, plus anything we need to decide
first\>

# 8. Parking Lot

Write new ideas here instead of building them. Look over the list at the
end of each phase.

-   (empty for now)

# 9. Starter STATUS.md

\# STATUS

Current phase: 1 (MVP)

Current batch: 0 - Setup

Last finished: none

Feel Gate: not yet

Open decisions: none

Notes:
