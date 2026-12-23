# Gold Timer

Gold Timer extends the native stopwatch in **WoW Forever** with a maximized view that shows your **estimated gold per hour** and **total loot value**.

It includes an Auction House scanner and does not require any third-party addons.

[Install from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/)

## Using the stopwatch

- Use **/timer**, **/stopwatch** or **/sw** to open the stopwatch in its native minimized state.
- Use **/goldtimer**, **/gt**, Gold Timer's minimap button, or the Addon Compartment to open the stopwatch in its maximized view.
- Use the arrow button next to the stopwatch close button to toggle between the minimized and maximized views.

## Track a session

Your loot is being tracked whenever the stopwatch is running, even in its minimized view.

- **Play** starts or resumes the timer and loot tracking.
- **Pause** stops the timer and tracking.
- **Close** pauses the timer and tracking.
- **Reset** clears the timer and session.

Right-click the stopwatch in either view to change settings. Enable **Start on loot** to start or resume the stopwatch automatically when you loot.

After a reload or login, the timer and session are restored in a paused state.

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
- Otherwise, visit your faction's Auction House, maximize the stopwatch and click **Scan**. You can scan once every 15 minutes per account.
- Characters on the same faction and ruleset share scan prices.
- Gold Timer's scanner only considers items with at least five buyout listings. It then uses the second-lowest price.
- Until auction prices are available, Gold Timer uses vendor prices. Scanning automatically updates your current session.

## Display

- Right-click the stopwatch and choose **Direction** to extend the gold panel **Up**, **Down**, **Left**, or **Right**.
- Shift-click the minimap button to hide it. Type **/gt minimap** to restore it.

## Supported languages

Gold Timer automatically uses your WoW text language. It supports English, French, German, Spanish, Portuguese, Korean, Russian, Simplified Chinese, and Traditional Chinese.

Suggestions to improve translations are welcome!
