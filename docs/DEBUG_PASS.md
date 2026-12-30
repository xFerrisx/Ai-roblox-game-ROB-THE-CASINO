# Debug pass: Roblox API and Studio Play safety

Date: 2026-12-30
Scope: every file under `src/` (21 files). Checked each Roblox API write, enum, property name, prompt field, and throw-and-catch path against what a normal server Script or client LocalScript may do at runtime, including unpublished Studio Play.

## Round 3: Studio log check after the place-file fix

Studio log `0.751.0.7511608_20261230T155111Z_Studio_1ECF2_last.log` shows:
- 15:51:17 UTC: Studio opened `C:/Users/jayde/Downloads/Rob the Casino/RobTheCasino.rbxl`. That copy was built at 10:41 local, before the place-file chat fix was built at 10:53 local.
- 15:51:22 UTC: `[Bank-o-Robux] DataStore is not available in this unpublished Studio place. Using temporary in-memory saves.`, `server v0.4.0 loaded`, `loaded profile for UkeNagashii ... $0`. The server and the in-memory saves work.
- 15:51:22 UTC: `Error: GetCore: PlayerBlockedEvent has not been registered by the CoreScripts`, `Script 'Players.UkeNagashii.PlayerScripts.ChatScript.ChatMain', Line 970`. This is the same Roblox legacy chat error, from the old place copy that was still in memory.
- No error from project code appears in the log.
- The file on disk now has the fix: XML build shows `<Item class="TextChatService"><Properties><string name="Name">TextChatService</string><token name="ChatVersion">1</token></Properties></Item>`, and the binary file has property `ChatVersion` (type byte `0x12` = Enum) with the 4-byte value `00 00 00 01` (token 1 = `TextChatService`).
- Limit: Studio reads place settings when it opens the file. If the place is already open, Studio keeps the old copy until the file is opened again. Close the place (or Studio) and open the new `RobTheCasino.rbxl`. No script can change this at runtime, and no script can stop Roblox's own legacy chat CoreScript from loading when the place selects it.

## Round 2: Studio stop at `ChatMain` line 970 (`GetCore("PlayerBlockedEvent")`)

The line `PlayerBlockedEvent = StarterGui:GetCore("PlayerBlockedEvent")` is **not in this project**.
- It is not in `src/`, `tests/`, docs, or the built `RobTheCasino.rbxl` (checked the Rojo XML build and the binary file: 0 matches).
- Studio log `0.751.0.7511608_20261230T151248Z_Studio_EA38E_last.log` line 2047-2050 shows:
  `Error: GetCore: PlayerBlockedEvent has not been registered by the CoreScripts`
  `Script 'Players.UkeNagashii.PlayerScripts.ChatScript.ChatMain', Line 970`
- `ChatScript.ChatMain` is Roblox's built-in Legacy Chat CoreScript, inserted by Roblox into every player's `PlayerScripts`, not by our place. `StarterGui:GetCore` is also not allowed from normal scripts. In Studio version 0.751 the legacy chat script asks for a core script that is not registered, so the debugger stops there before any game code runs. Right before that, the log shows our server ran fine: `[Bank-o-Robux] loaded profile for UkeNagashii (12258380569): $0`.
- First try (reverted): `src/Main.server.luau` set `TextChatService.ChatVersion = Enum.ChatVersion.TextChatService` at server start. A running Script cannot write `ChatVersion`: it is a Studio-only setting. The debugger stopped on that line too. The assign and its comment are removed.
- Correct fix: `default.project.json` now has a `TextChatService` service node with `$properties: { "ChatVersion": "TextChatService" }`. Rojo 7.8 writes it into the place as `<Item class="TextChatService"><Properties><string name="Name">TextChatService</string><token name="ChatVersion">1</token></Properties></Item>`. Token 1 is `Enum.ChatVersion.TextChatService` (LegacyChatService is 0). The built `RobTheCasino.rbxl` therefore carries the setting itself. With `ChatVersion` set to `TextChatService`, Roblox does not load the legacy `ChatScript.ChatMain` CoreScript. No chat feature was added or changed in this project.
- Limits: if you replace the place in a running Studio session, the open place keeps the old setting. Close it, then open the new `RobTheCasino.rbxl` (or restart Studio). In a published place, check Game Settings > Chat version once.

## Round 1 fixes (previous pass)

1. `src/server/World.luau`: removed `Workspace.FallenPartsDestroyHeight = Hideout.fallenPartsDestroyHeight()`.
   - Why: `Workspace.FallenPartsDestroyHeight` is writable only by a Studio plugin or the command bar. A running Script throws on the assign. A `pcall` hid the message from Output but the debugger still stopped on it.
   - Effect: Roblox's default destroy height (-500) stays. The hideout floor is at y = 0, and the server's fall check resets a character below y = -20 every 0.5 s. Nothing is lost.
2. `src/shared/Hideout.luau`: removed the now-unused `Hideout.fallenPartsDestroyHeight()` helper.
3. `src/shared/Config.luau`: removed the unused `HIDEOUT.FALLEN_PARTS_DESTROY_HEIGHT` and `RUN_LAYOUT.FALLEN_PARTS_DESTROY_HEIGHT` values. Updated the `FALL_RESET_HEIGHT` comment. No balance number changed.
4. `tests/cases_hideout.luau`: updated the fall test. It now checks that the reset height is above the Roblox default destroy height (-500) instead of testing the removed helper.
5. `src/client/LobbyUI.luau`: fixed 5 wrong property reads: `toast.UIStroke`, `visibilityButton.UIStroke`, and `tab.UIStroke`. `UIStroke` is a child instance, not a property of Frame or TextButton, so each read would throw "UIStroke is not a valid member". Now uses the new `UIKit.strokeOf(guiObject)` helper, which finds the `UIStroke` child with `FindFirstChildOfClass`.
6. `src/client/UIKit.luau`: added `UIKit.strokeOf`.
7. `src/client/RunPrompts.luau`: clears its `bound` table entry when a cloned prompt is destroyed (`Destroying` event). Before, every finished run left destroyed prompt instances in memory. This is not a crash fix.
8. `src/shared/Types.luau`: `RunPhase` now matches the real phases used by Milestone 2 (`"loading" | "playing"`). The type was not used at runtime.
9. `README.md`: updated the fall safety line to match the removed property write.

## Files checked

- `src/Main.server.luau`: services, remote creation, memory-only decision, `OnServerInvoke` pcall, teleport (`PivotTo`, `AssemblyLinearVelocity`), fall guard, respawn teleport, `BindToClose`, reveal loop. No invalid property or enum found.
- `src/Main.client.luau`: waits for remotes and modules, request pcall, state event, retry loop. No issue found.
- `src/server/World.luau`: part, light, prompt, spawn pad creation; `Lighting` properties (Ambient, OutdoorAmbient, Brightness, ClockTime, GlobalShadows) are server-writable; `SpawnLocation.Enabled/Duration/Neutral` valid; prompt fields valid; `FallenPartsDestroyHeight` write removed.
- `src/server/RunWorld.luau`: ServerStorage build, Workspace reveal folder, `Clone`, `Destroy`, prompt on part, attributes. All valid for a server Script.
- `src/server/RunService.luau`: pure Lua, no Roblox API.
- `src/server/ProfileService.luau`: memory store, `useMemoryOnly`, direct `GetDataStore` only when allowed, retry pcall. No `GetDataStore` in unpublished Studio.
- `src/server/LobbyService.luau`: pure Lua.
- `src/server/ClassShop.luau`, `src/server/CosmeticShop.luau`, `src/server/DailyRewards.luau`, `src/server/ProfileSchema.luau`: pure Lua.
- `src/shared/Config.luau`, `src/shared/Types.luau`, `src/shared/Hideout.luau`, `src/shared/RunLayout.luau`, `src/shared/Net.luau`: data and pure functions. No Roblox API.
- `src/client/LobbyUI.luau`: ScreenGui, Frame, TextLabel, TextButton, TextBox, ScrollingFrame, UIListLayout, UIPadding, UICorner, UIStroke, ProximityPrompt calls. Enums valid (`AutomaticSize.Y`, `ScrollingDirection.Y`, `SortOrder.LayoutOrder`, `TextXAlignment.Left`, `ZIndexBehavior.Sibling`). `UIStroke` reads fixed.
- `src/client/UIKit.luau`: all instance and property names valid; `UDim` `.Offset`/`.Scale` use valid; `TextBox.FocusLost` passes `enterPressed`.
- `src/client/HideoutStations.luau`: `WaitForChild` with timeouts, prompt `Triggered`, distance check. No issue found.
- `src/client/RunPrompts.luau`: watches `DescendantAdded`, binds prompt `Triggered`, fixed `bound` cleanup.
- `src/client/Theme.luau`: pure data and formatting.

## Lint tool note

- The repo CI pins selene 0.28.0. With 0.28.0: 0 errors, 0 warnings.
- A newer selene 0.33.0 adds 53 style-only warnings about `UDim2.new` with only scale or offset values. They are style hints, not errors, and the layout values are correct. Not changed to keep the diff small.

## Not verified offline (no Studio run here)

- Real Studio Play execution after the chat fix. The fixes are checked by static analysis and headless tests only.
- Studio Play after the place-file chat fix. The XML build was checked, but no Studio run was done here. If Studio still stops in `ChatScript.ChatMain`, the open place is not the rebuilt file: close Studio, open the new `RobTheCasino.rbxl`, or set `TextChatService.ChatVersion` to `TextChatService` by hand in Properties as a fallback.
- A published place used in Studio with "Enable Studio Access to API Services" turned OFF: `GetDataStore` still throws there. Roblox gives no non-throwing way to test this setting. Live servers and published Studio with API access ON work.
- Real DataStore network errors (throttling, outage) still throw inside `pcall` in `ProfileService._withRetry`. That path is not reached in unpublished Studio, because memory-only mode is used there.
- Android and iOS touch layout and readability could not be viewed here.
- Placeholder Robux product IDs stay 0. No MarketplaceService or BadgeService calls exist, so no published-place-only service is touched.
