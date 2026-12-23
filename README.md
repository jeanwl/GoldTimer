# Gold Timer

Gold Timer extends the native stopwatch in **WoW Forever** with a maximized view that shows your **gold per hour** and **total loot value**.

It uses prices from **Auctionator** to estimate your loot value. If Auctionator is not installed, Gold Timer falls back to its built-in Auction House scanner. No third-party addons are required.

[Install from CurseForge](https://www.curseforge.com/wow/addons/gold-timer/)

## Using the stopwatch

Open the stopwatch using Gold Timer's minimap button, the Addon Compartment, or the native commands **/timer**, **/stopwatch** or **/sw**.

Use the arrow button next to the close button to switch between the minimized and maximized views.

## Track a session

Your loot is being tracked whenever the stopwatch is running, even in its minimized view.

- **Play** starts or resumes the timer and loot tracking.
- **Pause** stops the timer and tracking.
- **Close** pauses the timer and tracking.
- **Reset** clears the timer and session.

Enable **Start on loot** in the right-click menu to start or resume the stopwatch automatically when you loot.

Gold Timer restores your session with the stopwatch paused when you reload the UI or log back in.

## Review your loot

- Click **Total** to open **Session Loot**.
- Check **Combine and sort** to group items and sort them by value.
- Mouse over an item or stack and click **Exclude** to remove it from the session.

## Item pricing

Gold Timer compares the vendor, Auction House, and disenchant values of each item and uses the highest one.

Auction House and disenchant values account for the 5% auction cut.

Choose which values to consider under **Loot Value** in the right-click menu.

## Disenchanting

- Gold Timer only considers the disenchant value of **Bind on Pickup** items if you're an enchanter.
- If the disenchant value for an item is the highest value, a disenchant icon will show in **Session Loot**.
- Materials obtained from disenchanting are not added to **Session Loot**.
- Disenchant values are averages. Actual results may vary.

## Auction House scanning

If **Auctionator** is installed, Gold Timer uses its prices and disables the built-in scanner.

To use the built-in scanner, visit your faction's Auction House, right-click the stopwatch and select **Scan Auction House**.

- The scanner only considers items with at least five buyout listings.
- It uses the second-lowest buyout price.
- Characters on the same faction and ruleset share scan prices.

## Display

- Right-click the stopwatch and choose **Direction** to extend the gold panel **Up**, **Down**, **Left**, or **Right**.
- Shift-click the minimap button to hide it. Type **/gt minimap** to restore it.

## Supported languages

Gold Timer automatically uses your WoW text language. It supports English, French, German, Spanish, Portuguese, Korean, Russian, Simplified Chinese, and Traditional Chinese.

Suggestions to improve translations are welcome!
