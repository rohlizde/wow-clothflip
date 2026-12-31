# ClothFlip

A WoW Forever addon: watch one item on the auction house and buy what is listed under your price, with
one key press per purchase, in place of choosing the offer in Auctionator and pressing OK in the pop-up.

## Install

Copy the `ClothFlip` folder into `/Applications/World of Warcraft/_forever_/Interface/AddOns/` and enable it
at the character screen. (For development, `make link` points that folder at this repository instead.)

## Use

1. Open the auction house. The ClothFlip panel appears beside it; drag it anywhere, it stays there.
2. **Item**: search for it in the auction house (or Auctionator) and press **Use shown**. Or click in the box and
   shift-click the item, or type `/cf item <shift-click>` in chat.
3. **Most per piece**: e.g. `2s`, `1s99`, `1g20s`. Or `/cf price 1s99`.
4. **Search** starts watching: it searches, then looks again every 2 seconds. A chime sounds when something is
   listed under your price. Press again (**Stop**) to stop.
5. **Buy** buys what is under your price, with one press:
   - Goods sold as one pooled quantity (price rows, like silk): as soon as pieces are under your price, ClothFlip
     asks the game for the total in the background, and the button shows it, e.g. **Buy 29 · 57s 94c**. One press
     buys exactly that. If the price moves above yours, the button goes back to plain **Buy** and nothing is bought.
     If the price changes *during* the buy (someone bought part of it) and is still at or under yours, ClothFlip
     buys at the new price and says so in chat; if the game wants a press for that, the button shows the new price
     and the chime sounds. Over your price, nothing is bought.
     (If the game refuses to quote without a key press, ClothFlip says so in chat and Buy takes two presses.)
   - Goods sold as separate stacks: one stack per press; the list refreshes right after, so keep pressing.
   When a press would buy, you can't miss it: the panel pulses green, the Buy button glows, a big line says
   **BUY NOW 29 for 57s 94c**, and a warning appears in the middle of the screen. Otherwise the Buy button is dimmed.
6. Bind keys under Esc → Key Bindings → AddOns → ClothFlip ("Search / stop watching", "Buy the cheapest under
   my price") and keep pressing Buy.

What the panel says:
- "The auction house is busy. Press Buy again." — it takes one request at a time, and the game allows a
  purchase only during your press, so it cannot wait in a queue.
- "bought …" is printed only when the game confirms the purchase (as Mastercraft counts it), so it matches your
  mailbox. "not bought: …" (red) means nothing was spent; it looks again at once.
- Something does nothing? Type `/cf debug`: every step and every answer from the auction house is printed in
  the chat. `/cf debug` again turns it off.
- **Timings**, in milliseconds, to find your sweet spot (bottom of the panel, or in chat; saved between sessions).
  Typing a number in range saves it at once, no Enter needed; a number out of range is moved into it, and
  anything else is refused, with the reason in chat, when you leave the box. Escape undoes the typing.
  - *Search* (`/cf refresh 2000`): between searches, 500–10000 ms. Default 2000.
  - *Hold* (`/cf hold 4000`): how long the price on the Buy button is kept before it is checked again,
    1000–30000 ms. Default 4000. Each check briefly replaces the price, and a press in that moment buys
    nothing, so a longer hold makes buying easier; a shorter one keeps the price fresher.
- Spending is capped per session: `/cf budget 10g` (default 10g), `/cf reset` to start the count again.

## Reagents: pick one and flip

Keep a list of the reagents you flip, each with the price you resell it at. ClothFlip suggests the most to pay
so that every piece earns your profit after the auction house keeps its 5%:
**most to pay = sell price × 0.95 ÷ (1 + profit %)**. With a sell price of 2s and 20% profit, that is 1s 58c.

- **Pick**: press **Reagents** at the top of the panel beside the auction house and click a reagent. Its item and
  price are set and searching starts at once (a search already running is stopped and restarted). Then press
  Buy as before.
- **Edit the list**: Esc → Options → AddOns → **ClothFlip**, or `/cf reagents`, or **Edit the list…** in the
  Reagents list. Per reagent:
  - *Sell at*: what you resell it for. Leave it empty to use *Market*.
  - *Market*: the cheapest price others listed it at, the last time ClothFlip watched it (saved between
    sessions).
  - *Suggested*: the most to pay for your profit, from *Sell at* (or *Market*).
  - *Your max*: set it to pay a different maximum than the suggestion; empty uses the suggestion.
  - **x** removes it. **Add** takes a shift-clicked item or an item id. **Starter list** puts back the list it
    comes with (cloth, herbs, ore, leather), after asking.
- **Profit** (`/cf profit 20`): percent on what you pay, 0–500, default 20.

Boxes save as you type a readable price (no Enter needed); anything else is refused, with the reason in chat,
when you leave the box, and Escape undoes the typing.

## Why a press per purchase

The game lets an addon buy only during a key press or a click; anything that buys without one is refused by the
game (and is against the rules). ClothFlip does all the searching and checking; you only press.

## Selling to vendors

At any vendor, a square icon framed like the game's junk pouch sits inside its window, just left of the game's junk pouch (and left of the
repair buttons at a vendor who repairs). The number on it is how many pieces from your sell list are in your
bags (it grows as you craft), and with one kind of item it shows that item's icon; it is grey when there are none. Hover it for the items and what the vendor pays; click to sell them;
right-click to edit the list.

- **Auto** items are sold on their own as soon as a vendor's window opens: Heavy Silk Bandage starts on the list
  as Auto.
- **Keep** holds back that many pieces of an item. Whole stacks are sold, biggest first, so what stays is as
  close to Keep as your stacks allow.
- The list: Esc → Options → AddOns → ClothFlip → **Selling**, or `/cf sell`. Add an item by shift-clicking it into
  the Add box or typing its id. `/cf sell now` sells the list at an open vendor.
- Safe by design: the game sells an item only while a vendor's window is open (otherwise the same action uses it),
  so each sale checks that the window is still open and the bag slot still holds that item, and selling stops
  the moment the window closes. Items a vendor will not buy are never touched.

## Crafting time left

After **Create All** (or any count above 1) in a profession window, a small panel at the window's bottom right shows
what you are crafting, how many are left, the time left, and the clock time it should be done, with a bar that fills
as you go. The time per craft is measured while you craft (the cast plus the game's pause between crafts) and
remembered for each recipe, so the next batch starts with a good guess. It hides when the batch ends or is
interrupted, and for a single craft.

Switch it off or on in Esc > Options > AddOns > ClothFlip > Crafting, or with `/cf craft off` and `/cf craft on`.

## What the mailbox holds

At a mailbox, a panel beside the Inbox adds up every message: how many there are, all the gold in them, and each kind
of item with its icon, pieces and name (for example 220 x Silk Cloth), the most pieces first. It follows along as
you take mail. Hover an item for its tooltip and how many messages it is in; with more than 12 lines, scroll.

- Cash on delivery items are not yours until you pay, so they are not counted; the last line names them.
- The game lists only part of a very full mailbox at a time; the panel says how many messages are still to come.
- It sits right of the mailbox, or of the letter you have open. Drag it by its title to move it; `/cf mail reset` puts it back.
- It only reads the mailbox: it never opens or takes anything.

Switch it off or on in Esc > Options > AddOns > ClothFlip > Mailbox, or with `/cf mail off` and `/cf mail on`.

## Statistics

ClothFlip keeps what you buy with it, what you craft from that, and what you sell to vendors, and shows the money
spent and earned, the profit and the crafting time: Esc > Options > AddOns > ClothFlip > **Statistics**, or
`/cf stats`. Choose a day, a week, a month or all time, and one material or all of them; **History** lists every event.

- Profit is counted on the day you sell, against what those pieces cost. What you have not sold yet is shown apart.
- The oldest bought pieces are used first. Cloth you did not buy with ClothFlip is left out.
- Sales by the sell button, by Auto, or by right-clicking an item at a vendor count. Dragging an item onto the vendor
  is not seen. Buying an item back undoes its sale.
- Right-click a row to take pieces out that you used, gave away or destroyed. `/cf stats reset` starts again.
- It is saved when you log out or `/reload`, per realm, for all your characters together.
- To keep to its column, money on the page is rounded: to whole silver from 1 gold, to whole gold from 1000 gold.
  Hover a row or a box for the full amount. The numbers kept and added up are always exact.

The rules in full: [docs/statistics](docs/statistics/README.md).

## The minimap button

A ClothFlip button sits on the edge of the minimap. Click it for a short menu: Statistics, the settings pages
(reagents, selling, crafting, mailbox) and "What's new". Drag it along the edge to move it. **Hide this button** in
the menu, or `/cf minimap`, hides it; `/cf minimap` shows it again. An addon that gathers minimap buttons into one
bag picks it up like any other.

## Changes

After an update, the first login shows what is new since the version you last saw, once. `/cf changes` shows
every version's notes again.

- **2.8.0** The Statistics columns no longer run into each other: money is rounded to fit, with the full amount in
  the tooltip. A button on the minimap opens a menu of ClothFlip's pages; `/cf minimap` hides or shows it.
- **2.7.0** One look for every window, with item icons ([docs/style](docs/style/README.md)); the Buy button is green
  when a press buys. The first press of Reagents opens the list.
- **2.6.0** Statistics: what you bought, crafted and sold, the profit and the crafting time, by day, week, month and
  all time. A purchase confirmed just after the auction house closes is no longer lost.
- **2.5.0** What the whole mailbox holds, beside the Inbox, with its own on/off setting.
- **2.4.0** Crafting time left beside the profession window, with its own on/off setting.
- **2.3.9** The gold coin is gone.
- **2.3.8** Greyed like the pouch when empty, not faded.
- **2.3.7** The sell button's glow shows only on hover.
- **2.3.6** The sell button copies the junk pouch's own frame; `/cf look` describes it.
- **2.3.5** The sell button looks like the game's item slots.
- **2.3.4** The sell button hides on the Buyback tab.
- **2.3.3** A gold coin on the sell button, so it reads as selling.
- **2.3.2** The sell button counts pieces and shows the item's icon.
- **2.3.1** The sell button is a square icon inside the vendor's window, beside the junk pouch.
- **2.3** Selling to vendors: the Sell list button, Auto and Keep, and the Selling settings page.
- **2.2** This window.
- **2.1** `/cf record` keeps every step at the auction house, to send when something goes wrong; the session is
  replayed as a test so the bug cannot come back.
- **2.0** The reagent list with suggested prices (settings page), and the Reagents button: one click sets the
  item and price and starts searching. `/cf profit`.
- **1.9** Unmistakable when a press would buy: green pulse, glowing Buy, BUY NOW line.
- **1.8** Timings in milliseconds, saved as you type.
- **1.0 to 1.7** Any item under your price, one press per purchase; purchases counted only when the game
  confirms them; a price that moves during the buy but stays under yours is bought.

## When something goes wrong: record it

Type `/cf record` before you start, use ClothFlip as usual, and `/cf record` again when it has gone wrong.
ClothFlip keeps your presses, what it asked the auction house, what the auction house answered (the listings
and prices), and what it told you, nothing else. `/reload` or log out to save it, then say so: the recording
becomes a test that replays exactly that session, so the bug, once fixed, cannot come back. The last five
recordings are kept; `/cf record clear` removes them.

## Development

Everything runs on the Mac with LuaJIT, which is Lua 5.1 like the game.

```
make setup   # once: luajit, luarocks, then busted and luacheck into .rocks/
make link    # the game loads the addon from this repository; after an edit, /reload in the game
make check   # luacheck, then every test
make traces  # copy new /cf record sessions from the game's saved settings into spec/traces/
```

- `spec/support/game.lua` is a stand-in for the game: it loads the addon in the `.toc`'s order, with a clock
  and timers, frames and events, a fake auction house whose listings a test sets, the chat and your money.
  `spec/buying_spec.lua` drives whole flows through it, one test per bug met in the game.
- `spec/replay_spec.lua` replays every file in `spec/traces/` against the addon as it is now. Each must replay
  without an error, never say "bought" more often than the game confirmed a purchase, and stay within the budget.
  To turn a recording into a test of the fix, add to it, for example,
  `expect = { bought = 1, spent = 2160, said = { "moved to" }, never = { "not bought" } }`.
- Windows and layout cannot be checked here; that last step is in the game (`/reload`, BugSack for errors,
  `/fstack` to name the frame under the mouse).
