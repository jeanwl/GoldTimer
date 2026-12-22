# Gold Timer

Gold Timer adds **estimated gold per hour** and **total loot value** to the built-in stopwatch in **WoW Forever**.

It includes an Auction House scanner and works without other addons.

[Install from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/)

## Open Gold Timer

- Click Gold Timer's minimap button.
- Select Gold Timer from the Addon Compartment (near the minimap).
- Type **/gt**.

## Track a session

- Press **Play** to start tracking your loot.
- To start or resume automatically when you loot, right-click the stopwatch and check **Start on loot**. It's off by default.
- Press **Reset** to clear the session.
- Your session is saved across reloads and logouts.
- Closing Gold Timer pauses the timer and does not clear the session.

## Review your loot

- Click **Total** to open **Session Loot**.
- Check **Combine and sort** to group items and sort them by value.
- Mouse over an item or stack and click **Exclude** to remove it from the session.

## Item pricing

Gold Timer uses the highest available value for each item. Right-click the stopwatch to change the options under **Loot Value**. Changes apply immediately to the current session.

- Gold Timer always considers the **vendor price**. Uncheck **Auction House** to use vendor prices only.
- **Auction House** is on by default. It estimates the item's sale value after the 5% auction cut.
- **Disenchant** estimates the auction value of the materials after the same 5% cut. It's off by default and requires **Auction House**.

## Disenchanting

- Gold Timer only checks the disenchant value of **Bind on Pickup** items if you are an enchanter.
- A Disenchant icon beside a price in **Session Loot** means the materials have the highest estimated value.
- Gold Timer ignores materials obtained from disenchanting to avoid double counting.
- Disenchant values are averages. Actual results may vary.

## Auction House scanning

- If **Auctionator** is detected, Gold Timer uses Auctionator prices and disables its own scan feature.
- Otherwise, visit your faction's Auction House and click **Scan**. You can scan once every 15 minutes per account.
- Characters on the same faction and ruleset share scan prices.
- Gold Timer's scanner only considers items with at least five buyout listings. It then uses the second-lowest price.
- Until auction prices are available, Gold Timer uses vendor prices. Scanning automatically updates your current session.

## Display

- Right-click the stopwatch and choose **Direction** to extend the gold panel **Up**, **Down**, **Left**, or **Right**.
- Shift-click the minimap button to hide it. Type **/gt minimap** to restore it.

## Supported languages

Gold Timer automatically uses your WoW text language. It supports English, French, German, Spanish, Portuguese, Korean, Russian, Simplified Chinese, and Traditional Chinese.

Suggestions to improve translations are welcome!
