# Gold Timer

Gold Timer extends the native stopwatch in **WoW Forever** to display your **gold per hour** and **total loot value**.

It uses prices from **Auctionator** to estimate your loot value. If Auctionator is not installed, Gold Timer falls back to its built-in Auction House scanner. No third-party addons are required.

[Install from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/)

## Using the stopwatch

- Click the stopwatch minimap button.
- Select **Stopwatch** in the **Addon Compartment**.
- Above the minimap, click the time to the right of the zone name, then select **Show Stopwatch**.
- Use native commands **/sw**, **/timer** or **/stopwatch**.
- Use the arrow button next to the close button to switch between the minimized and maximized views.
- Right-click the stopwatch to access options.

## Tracking a session

- Gold Timer tracks loot whenever the stopwatch is running, even when minimized or hidden.
- Resetting the stopwatch clears your session loot.
- Enable **Start on loot** in the right-click menu to automatically start or resume tracking when you loot.
- Your session survives UI reloads and logouts. Logging back in restores it paused.

## Reviewing your loot

- Click **Total** to open **Session Loot**.
- Mouse over an item or stack and click **Exclude** to remove it from the session.

## Item pricing

Gold Timer compares the vendor, Auction House, and disenchant values of each item and uses the highest one.

- Auction House and disenchant values account for the 5% auction cut.
- Choose which values to consider under **Loot Value** in the right-click menu.

## Disenchanting

- Gold Timer only considers the disenchant value of **Bind on Pickup** items if you're an enchanter.
- A disenchant icon in **Session Loot** means that disenchanting offers the highest estimated value.
- Materials obtained from disenchanting are not added to **Session Loot**.
- Disenchant values are averages. Actual results may vary.

## Auction House scanning

If **Auctionator** is installed, Gold Timer uses Auctionator prices and disables the built-in scanner.

- To use the built-in scanner, visit your faction's Auction House, right-click the stopwatch and select **Scan Auction House**.
- The scanner only considers items with at least five buyout listings.
- It uses the second-lowest buyout price.
- Characters on the same faction and ruleset share scan prices.

## Supported languages

English, French, German, Spanish, Portuguese, Korean, Russian, Simplified Chinese and Traditional Chinese.

Suggestions to improve translations are welcome!
