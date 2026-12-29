# Bank-o-Robux: Design Document

Working title: **Bank-o-Robux**
Platform: Roblox, PC and mobile, mid-range device target
Genre: Co-op heist / dungeon-style run game with matchmaking-style lobbies
Team: Solo developer with AI assistance

---

## 1. Overview

Players form a crew in a lobby, choose a difficulty, and attempt a run on the Bank-o-Robux. The casino's exterior is fixed, but the interior is assembled from a template each run, so no two runs share a layout while the overall structure stays familiar. A run ends when someone finishes at the van. Money earned from runs buys classes and gear for future runs.

**Pillars**
- **Stealth first, with recovery:** Getting caught is costly but not fatal. Teamwork can rescue a run.
- **Every run is different:** Procedural layouts from a shared template.
- **Fair economy:** Payout depends on what reaches the van. Robux buys convenience and expression, never a pay-to-win gate on the core payout.
- **Readable at a glance:** Lobby badges, guard states, and heat should be understandable without a tutorial.

---

## 2. Visual Direction

- **Art style:** Gritty and dim. Low-key lighting, harsh shadows, and flashing alarm lights as the main color sources.
- **Palette:** Dark base (charcoal, deep blue, black marble) with red alarm accents and warm gold for loot and the vault.
- **Readability:** Guards, loot, and the van must stand out against dark surroundings. Use outlines, emissive highlights, or rim lighting on interactables.
- **Performance:** Mid-range phones are a target, so use low-poly geometry, shared materials, and limited real-time lights.

---

## 3. Camera and Controls

- **Camera:** Third-person over-shoulder.
- **Core actions:** Move, sprint (noisy), crouch (quiet), pick up / drop loot, revive, interact (terminals, doors, vault).
- **Mobile:** Touch controls with on-screen buttons for interact, crouch, and revive. Interaction prompts must be large.

---

## 4. Lobby

### 4.1 Lobby listing
- Lobbies appear in a browser with a capacity badge such as `0/5` or `2/4`.
- Host sets max player count per lobby (1 to 5).
- Lobbies can be **public** (shown in the browser) or **private** (join by code or invite).

### 4.2 Difficulty selection
- The host chooses the difficulty and locks it in. Others join at that tier.
- Difficulty affects: loot pool size and value, guard count and strength, detection sensitivity, heat rise rate, and vault pattern complexity.
- Difficulty **does not** set payout. Payout comes from loot delivered to the van.

**Difficulty tiers (initial)**

| Tier | Guards | Heat rise | Loot pool | Notes |
|---|---|---|---|---|
| Easy | Few | Slow | Smaller | Learning runs |
| Normal | Standard | Moderate | Standard | Default |
| Hard | Strong detection | Fast | Larger | Tougher vault |
| Insane | Stacked | Fastest | Largest | Modifiers may apply |

*Exact numbers are tuning values for playtesting.*

### 4.3 Lobby settings
- Max players (1 to 5).
- Visibility (public / private).
- Difficulty (host-locked).

### 4.4 Classes
- **Robber** is the free default. Every player starts with it and it has **no buffs**.
- All other classes are unlocked by **grinding** (earning money from runs and daily rewards) or **paying** (money or Robux).
- Classes are selected in the lobby before the run starts.
- Class purchase prices are placeholders in the prototype and will be tuned later.

**Class roster (full game)**

| Class | Intended role | Status |
|---|---|---|
| Robber | Default, no buffs | Prototype |
| Hacker | Terminal hacks, camera and door control | Planned |
| Lock Picker | Faster door and safe bypass | Planned |
| Climber | Vertical routes, vents, ledges | Planned |
| Dress Artist | Disguises, restricted-area access | Planned |
| Brute | Carry limit, tougher when downed | Planned |
| Runner | Speed, quicker trips to the van | Planned |

**Suggested additions (for your review)**
- **Spotter:** Shows guard vision cones on a short cooldown. Pairs with Hacker for an info-focused team.
- **Medic:** Faster teammate revives, with a small free revive.
- **Demolition:** Breaks walls and locks, but raises heat more than others.

These are ideas only. Keep or cut any of them.

### 4.5 Currency and economy
- **Money:** Earned from run payouts and daily rewards. Spent on classes and gear.
- **Robux:** Spent on classes, cosmetics, outfits, skins, and convenience items (such as instant revives in runs).
- **Payouts** are the main income. Daily rewards give players who aren't running a steady baseline.

### 4.6 Daily rewards
- Login-based reward. Each consecutive day increases the reward. A missed day resets the streak.
- Reward amounts and the streak cap are tuning values, set during the balance pass.

### 4.7 Cosmetics shop
- Skins, outfits, and similar items purchasable **with Robux only**. Money stays a grind currency.
- Cosmetics never change gameplay stats.
- Categories (first pass): outfits, skins, and van decals.

---

## 5. Run Gameplay

### 5.1 Run structure
Four phases, two required and two optional:
1. **Infiltration (required):** Enter the building without being caught or chased. Reach the vault wing undetected.
2. **Extraction (required):** Get loot to the van without being caught or tripping an alarm.
3. **Chase escape (optional, triggered):** Starts if the alarm is tripped or someone is spotted during infiltration. The team must lose guards before reaching the van.
4. **Fallout escape (optional, triggered):** Starts on a vault alarm, a player being caught, or a lockdown. Harder conditions such as shut doors, reinforced guards, and limited routes.

Phases are triggered by player actions, not by difficulty.

### 5.2 Procedural template
- The casino is a fixed set of zones: entrance, lobby, gaming floor, back-of-house, vault wing, loading dock/van.
- Two or three room variants per zone for the prototype.
- The **server** generates each run's layout at run start and replicates only what each player should see. Clients never receive the full map.
- The template guarantees the vault is always deep inside and the van is always reachable through at least one path.

### 5.3 Detection and heat
- **Detection:** Guards use vision cones and a noise radius. Sprinting and loud actions create noise.
- **Heat meter (per run):** Loud actions raise heat. Rising heat escalates guards and can lock routes. Heat resets each run.
- **Alarms:** Silent or local alarms start the chase phase. Vault alarms and lockdowns start fallout.

### 5.4 Loot and carrying
- Each loot item has a **value** and a **weight/size**.
- Each player has a **carry limit** (bag size or weight). Values are set per class during balance.
- **No time limit.** Players may make as many trips as they like while no one has been caught.
- **Dropping:** A downed player drops carried loot where they fell. Teammates can pick it up, subject to their own limits. Unrecovered loot is lost.

### 5.5 Vault
- Opened with a **quick-time-event mini-game**.
- Difficulty changes sequence length and timing windows.

### 5.6 Revives
- **Teammate revive:** Free. Takes time and can be interrupted by guards.
- **Robux revive:** Instant. Paid option that removes the wait. Placeholder price in prototype.
- Both options are available.

### 5.7 Finish run
- The van is where loot counts. Anyone can press **Finish run**.
- Pressing it starts a **hold** (around 3 seconds) with a visible countdown. Any player can cancel by pressing again or by moving away from the van.
- When the countdown completes, the run ends for everyone, using the state at that moment.
- Loot still on the floor or carried outside the van at finish is **lost**. Only loot inside the van counts.

---

## 6. Payout

- **Base share:** Total value of loot inside the van, split evenly among surviving crew members. Payout is linear, so $3 and $300,000 use the same split.
- **Reached the van:** Players at the van when the run finishes get **1.5×** their share.
- **Did not reach the van, but someone did:** **1×** their share.
- **Nobody reached the van:** Everyone gets **zero**.
- **Disconnects:** A player who disconnects forfeits their share, and their carried loot drops to the floor. Their forfeited share is redistributed among the remaining crew.
- **Rejoin window:** A disconnected player can rejoin the same run within about 60 seconds, if it's still active. Rejoining restores their status but not forfeited share.
- **Revived players:** Being caught and later revived does not remove the bonus. Reaching the van is what counts.

**Funding decision:** The 1.5× bonus is **accepted as inflation**. The team's total payout can exceed the pot. Track total money supply in playtesting and adjust the multiplier or the payout source if it grows too fast.

---

## 7. Economy Summary

| Source | Sink |
|---|---|
| Run payouts (money) | Classes (money or Robux) |
| Daily rewards (money) | Gear and upgrades (money or Robux) |
| Robux purchases | Cosmetics (Robux only) |
| | Instant revives (Robux) |

Money is the grind currency. Robux is a convenience and expression currency. Robux never changes the core payout.

---

## 8. Technical Notes

- **Authority:** Server owns run state, loot, payout, heat, and vault. Clients send inputs and display state.
- **Layout:** Generated server-side per run. Replicate only the visible area and discovered rooms.
- **Loot:** Each item has a server ID, value, and weight. The van is the only place loot counts as banked. Deliveries are validated server-side.
- **Dropped loot:** Server-side world object with position and owner. Recovery and despawn are managed on the server.
- **Detection:** Vision cones and noise radius. Keep guard count per room bounded for mid-range devices.
- **Lobby and matchmaking:** Capacity badges, host-locked difficulty, public/private visibility, rejoin window.
- **Persistence:** Money, classes, cosmetics, and daily reward state use DataStore with session locking and retry/backoff.
- **Mobile:** Touch controls and large prompts. Test on mid-range devices throughout.

---

## 9. Milestones

Each milestone ends in a playable or testable state.

### Milestone 1: Lobby foundation
- Lobby browser with capacity badges.
- Lobby creation with max player count and public/private visibility.
- Host-locked difficulty selection.
- Money and Robux balance display, with DataStore persistence.
- Robber as the default class. Class purchase flow with placeholder prices.
- Daily rewards with streak (placeholder amounts).
- Cosmetics shop with placeholder items (Robux-priced).
- **Done when:** Two test accounts can create, browse, join, and leave a lobby, and currency and daily rewards persist across sessions.

### Milestone 2: Run template and layout
- Fixed casino exterior and zone template.
- Two room variants per zone.
- Server-side layout generation per run.
- Replication of visible area only.
- **Done when:** Each new run produces a different valid layout, and the vault is always deep and the van always reachable.

### Milestone 3: Infiltration
- Player movement, sprint (noisy), and crouch (quiet).
- Guard vision cones and noise radius.
- Heat meter per run.
- Silent alarm triggers chase phase.
- **Done when:** A player can enter, reach the vault wing, and see detection and heat update, and a spotted player triggers the chase phase.

### Milestone 4: Extraction and payout
- Loot items with value and weight.
- Carry limits and pickup/drop.
- Dropped loot as a server-side object with recovery.
- Van delivery and payout (1× and 1.5× tiers, zero on total failure).
- Finish-run hold with cancel.
- Disconnect handling, rejoin window, and share redistribution.
- **Done when:** A full run ends with correct payouts and a test suite confirms each payout tier.

### Milestone 5: Chase and fallout phases
- Chase escape state and guard pursuit.
- Fallout escape conditions (shut doors, reinforced guards, limited routes).
- Vault quick-time-event mini-game.
- Teammate revive (with interruption) and Robux revive.
- **Done when:** Alarm and caught events trigger the correct phases, and the vault can be opened and revived players can rejoin the run.

### Milestone 6: Classes
- Class selection and buff implementation.
- Class roster: Hacker, Lock Picker, Climber, Dress Artist, Brute, Runner, plus any approved additions.
- Class-specific abilities and carry limits.
- **Done when:** Each class has its buff and ability working in a run, and class purchases unlock them in the lobby.

### Milestone 7: Balance and polish
- Difficulty tuning (guard counts, heat rates, loot pools).
- Economy tuning (payouts, daily rewards, class prices, Robux prices).
- Money supply check given the 1.5× inflation.
- UI and audio polish, mobile controls.
- Playtesting with friends.

---

## 10. Timeline (Step-Based)

The timeline is ordered by dependency, not by dates. Each step begins when the previous one is done.

1. **Project setup:** Rojo structure, Luau strict mode, linting, and CI (see the roblox setup skill).
2. **Milestone 1:** Lobby foundation.
3. **Milestone 2:** Run template and layout.
4. **Milestone 3:** Infiltration.
5. **Milestone 4:** Extraction and payout.
6. **Milestone 5:** Chase and fallout phases, vault, revives.
7. **Milestone 6:** Classes.
8. **Milestone 7:** Balance and polish.
9. **Playtest release:** Closed test with friends, feedback loop back into balance.

Steps 2 and 3 can overlap if the lobby is stable enough. Milestones 4 and 5 should not start until Milestone 3 passes its "done when" check.

---

## 11. Risks

- **Scope:** A full run is a large system. Keep Milestones 3 to 5 small and playable before adding more.
- **Performance on mid-range phones:** Guard counts and layout size must be tested early on target devices.
- **Economy inflation:** The 1.5× bonus is uncapped. Track money supply during playtesting.
- **Exploit surface:** Payout, loot, and vault logic are server-authoritative. Keep client logic display-only.
- **Solo workload:** Use AI help for boilerplate, tests, and tooling so design time goes to gameplay.

---

## 12. Open Questions

1. **Class prices:** Money and Robux placeholder values per class.
2. **Carry limits:** Bag size or weight per class.
3. **Difficulty numbers:** Exact guard counts, heat rates, and loot pools per tier.
4. **Daily reward amounts:** Starting reward, growth per day, and streak cap.
5. **Suggested classes:** Keep, change, or cut Spotter, Medic, and Demolition.
6. **Cosmetics categories:** Confirm outfits, skins, and van decals as the first set.
