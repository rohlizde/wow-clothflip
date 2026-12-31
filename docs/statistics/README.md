# ClothFlip statistics: specification for approval

**Status:** approved, and built in version 2.6.0. The last test, in the game, is still open (section 8).

ClothFlip records each purchase, each craft and each sale. The **Statistics** page shows the profit for a
day, a week, a month and all time. You can select one material or all materials.

## 1. Your example

| Step | Quantity | Result |
|---|---|---|
| Buy Silk Cloth with ClothFlip | 100 pieces | You spend 1g 90s |
| Craft Heavy Silk Bandage | 50 pieces | 50 × 3.07 s = 153.5 s, shown as 2m 34s |
| Sell to a vendor | 50 pieces | You earn 2g |
| **Profit** | | **2g − 1g 90s = 10s** |

This is the page for that example:

![Day view for Silk Cloth: spent 1g 90s, earned 2g, profit 10s, crafting time 2m 34s](day-silk.png)

## 2. The page

Open the page in Esc > Options > AddOns > ClothFlip > **Statistics**, or type `/cf stats`.

The page uses the narrow, plain font that the game uses for chat (Arial Narrow). It does not use the decorative font of
the game titles. The other ClothFlip pages do not change.

The pictures come from a mock-up with sample data. Its font is only similar to the game font. The game will draw its own
buttons and coins. Each item has its real icon from the game.

The page opens with the material that you selected last. The first time, it opens with the material that you bought
last. For you, this is usually Silk Cloth.

| Control | Function |
|---|---|
| **Day, Week, Month, All time** | Selects the length of the period |
| **< and >** | Shows the period before or after |
| **Material list** | Selects all materials or one material. The list contains each material in the history |
| **Summary, History** | Shows the totals, or each recorded event |

The five boxes show these values:

- **Spent**: the money that you paid for materials in the period.
- **Earned**: the money that vendors paid you in the period.
- **Profit**: the money earned, minus the cost of the pieces that you sold.
- **Crafting time**: the time that you used to craft in the period, and the average time for each craft.
- **Not sold yet (cost)**: the cost of the materials and products that you have now. The period does not change this value.

### Week, all materials

A loss is red, has a minus sign, and points down.

![Week view for all materials, with one bar for each day and a table of materials and products](week-all.png)

### Month, all materials

![Month view for all materials, with one bar for each day](month-all.png)

### All time, all materials

The chart shows one bar for each month, for the last 12 months. The boxes and the table include the full history.

![All-time view for all materials, with one bar for each month](alltime-all.png)

### History

The newest event is at the top.

![History view with the time, event, item, pieces, crafting time, money and profit](history-day.png)

## 3. What ClothFlip records

| Event | When ClothFlip records it | Data |
|---|---|---|
| **Bought** | The game confirms a purchase that you made with ClothFlip | Material, pieces, total price |
| **Made** | A craft is complete, and it used material that you bought with ClothFlip | Product, pieces, materials used, time |
| **Sold** | A stack leaves your bags at an open vendor window | Item, pieces, money |
| **Bought back** | You buy a sold item back from the vendor | Item, pieces, money. This event cancels the sale |
| **Removed** | You remove pieces from the statistics (see section 4) | Item, pieces, cost |

- Each event also has the date, the time, the character and the realm.
- ClothFlip does not record purchases that you make without ClothFlip.
- ClothFlip records a sale from its sell button, an Auto sale, and a sale that you make by hand with a right-click.
- ClothFlip also records a material that you sell to a vendor without a craft.
- One batch of crafts is one event. If you stop a batch, ClothFlip records only the completed crafts.

## 4. Calculation rules

1. **First in, first out.** ClothFlip uses the oldest pieces first, at the price that you paid for them.
2. **Profit belongs to the day of the sale.** If you buy on Monday and sell on Tuesday, Monday shows the money spent.
   Tuesday shows the money earned and the profit.
3. **Profit is not always "earned minus spent".** Pieces that you did not sell are not a loss. Their cost is in
   **Not sold yet**.
4. **Bought pieces come first.** If you also have cloth from other sources, ClothFlip assumes that a craft uses the
   bought cloth first.
5. **Other cloth is not in the statistics.** If too few bought pieces remain for a craft, ClothFlip does not record
   that craft.
6. **Two bought materials in one product.** ClothFlip divides the money earned and the time between the materials, in
   proportion to their cost.
7. **Other reagents.** If a recipe also uses a reagent that you did not buy with ClothFlip, its cost is not known.
   The page puts a `*` next to that product and explains that the real profit is lower.
8. **Time.** ClothFlip records the crafting time of each batch, for example 50 Heavy Silk Bandages in 2m 34s. It
   measures the time from the start of the first cast to the end of the last craft. This time
   includes the short pauses between crafts.
9. **Rounding.** ClothFlip keeps exact times and rounds only the value on the page. Half a second rounds up.
   Money is kept and added in full copper. From 2.8.0 the page shows an amount of 1 gold or more in whole silver,
   and an amount of 1000 gold or more in whole gold, so that it fits its column. The tooltip of the row or the box
   has the full amount.
10. **Periods.** A day starts at 00:00 on the clock of your computer. A week starts on Monday. A month is a calendar
    month.
11. **Characters and realms.** All your characters on one realm share the same statistics. The page shows the realm of
    the character that you play.

**Remove pieces.** You can use a bandage, give it to a friend, or destroy it. ClothFlip does not see this. Click a
product in the table with the right button to remove its remaining pieces. ClothFlip asks you first. The profit does
not change.

## 5. Commands

| Command | Function |
|---|---|
| `/cf stats` | Opens the page |
| `/cf stats reset` | Deletes the full history of this realm. ClothFlip asks you first |

## 6. Limits

- The history starts when you install version 2.6.0. ClothFlip cannot find older purchases.
- The game saves addon data only at logout or `/reload`. If the game crashes, you lose the events after the last save.
- ClothFlip keeps the history without a time limit, until you delete it.
- ClothFlip does not see a sale if you drag the item to the vendor window. Use a right-click or the sell button.
- Some recipes make a variable number of products. ClothFlip counts the smallest number. Bandages always make one.
- If you close the auction house before the game confirms a purchase, ClothFlip waits 30 seconds for the answer.

## 7. Not in this version

- Sales in the auction house. See the draft in [auction-sales.md](auction-sales.md).
- Items that you trade or send by mail to other players.
- Export to a file, and profit for each hour of crafting.

## 8. How we test it

- An automatic test runs your example through the simulated game: buy 100, craft 50, sell 50. It must give the
  numbers in section 1.
- Other tests cover each rule in section 4, stopped batches, buyback, late purchase confirmations, and the change of
  day, week and month.
- You must do the last test in the game, because the simulated game cannot show windows. The published API documentation
  of WoW Forever 1.60.1 contains the functions for recipes, vendor sales and buyback that ClothFlip uses.

## 9. Your decisions

| Question | Your answer |
|---|---|
| Is "Heavy Silk Cloth" the item Heavy Silk Bandage? | Yes |
| Must this version record sales in the auction house? | No. A draft for later approval is in [auction-sales.md](auction-sales.md) |
| Must a sale by hand to a vendor count? | Yes |
| Must ClothFlip record the time to craft? | Yes. See section 4, rule 8 |

You approved the look of the page, with the real item icons.
