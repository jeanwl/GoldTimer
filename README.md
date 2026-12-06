# Gold Timer

Gold Timer is a World of Warcraft addon. It tracks your gold per hour while preserving the look and feel of the default UI, reusing the native stopwatch and loot window.

Built for **WoW Forever**. No other addons are required.

## Installation

[Install Gold Timer from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/).

## How to use

1. Type `/gt` or `/goldtimer` to open Gold Timer.
2. Press **Play** on the stopwatch to start tracking your gold and loot.
3. Click the **Total** row to open **Session Loot**. Use **Combine and sort** to group identical items and sort by value. Right-click an item to remove it from the session.
4. Press **Reset** to clear the session data.
5. For Auction House estimates, open the Auction House and click **Scan AH**. Keep it open until the scan finishes. Scans are limited to once every 15 minutes.

## How loot is valued

Items are valued at their vendor sell price or estimated Auction House value, whichever is higher.

Gold Timer only considers an item's Auction House value if it finds at least five buyout listings. It uses the second-lowest buyout price.

## Upcoming features

- **Session recovery** — restore tracked loot, elapsed time, and whether the stopwatch was playing or paused.
- **Shared Auction House scans** — reuse a scan across characters on the same realm and faction.
- **Optional third-party pricing** — read Auction House prices from supported addons when detected. Gold Timer's own scanner will remain available.
- **Localization** — translate Gold Timer's interface and messages.
- **Disenchant valuation** — add a Use Disenchant Value checkbox to a right-click menu on the Session Loot header.
