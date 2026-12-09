# Gold Timer

Gold Timer is a World of Warcraft addon. It tracks your gold per hour while preserving the look and feel of the default UI, reusing the native stopwatch and loot window.

Built for **WoW Forever**. No other addons are required.

## Installation

[Install Gold Timer from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/)

## How to use

- Use the minimap button, Addon Compartment or `/gt` to open Gold Timer Shift-click hides the minimap button. Type `/gt minimap` to bring it back.
- For an action bar shortcut, create a macro named `gt` with `/gt` as its only line. To give it the same pocket-watch icon as the minimap button, paste `/run EditMacro("gt", nil, 134376)` into chat.
- Press **Play** on the stopwatch to start tracking your gold and loot.
- Click the **Total** row to open **Session Loot**. Use **Combine and sort** to group identical items and sort by value.
- Mouseover any item in **Session Loot** and click the **Exclude icon** to remove it from your session and update your totals.
- Press **Reset** to clear the session data.
- For Auction House estimates, open your faction's Auction House and click **Scan AH**. Keep it open until the scan finishes. Full scans are limited to once every 15 minutes per account.
- Characters from the same ruleset and faction share prices from completed scans.

## How loot is valued

Items are valued at their vendor sell price or estimated Auction House value (after the 5% cut), whichever is higher.

Gold Timer only considers an item's Auction House value if it finds at least five buyout listings. It uses the second-lowest buyout price.

## Upcoming features

- **Session recovery** — restore tracked loot, elapsed time, and whether the stopwatch was playing or paused.
- **Horizontal layout** — offer a wider, shorter option for the stopwatch and gold display.
- **Undo Exclusions** — restore excluded loot, so you can check how excluding an item changes your gold per hour, then add it back.
- **Optional third-party pricing** — read Auction House prices from supported addons when detected. Gold Timer's own scanner will remain available.
- **Localization** — translate Gold Timer's interface and messages.
- **Disenchant valuation** — add a Use Disenchant Value checkbox to a right-click menu on the Session Loot header.
