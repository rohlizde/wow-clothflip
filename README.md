# ClothFlip

A WoW Forever addon: watch one item on the auction house and buy what is listed under your price, with
one key press per purchase, in place of choosing the offer in Auctionator and pressing OK in the pop-up.

## Install

Copy the `ClothFlip` folder into `/Applications/World of Warcraft/_forever_/Interface/AddOns/` and enable it
at the character screen.

## Use

1. Open the auction house. The ClothFlip panel appears beside it; drag it anywhere, it stays there.
2. **Item**: click in the box, then shift-click the item (a result in the auction house, or in your bags).
   Or `/cf item <shift-click>` in chat.
3. **Most per piece**: e.g. `2s`, `1s99`, `1g20s`, then Enter. Or `/cf price 1s99`.
4. **Search** starts watching: it searches, then looks again every 2 seconds. A chime sounds when something is
   listed under your price. Press again (**Stop**) to stop.
5. **Buy** buys the cheapest offer under your price:
   - Cloth and other goods sold as one pooled quantity (price rows, like silk): the first press takes **every
     piece under your price** and asks the game for the total; the second press confirms it (the game's own
     "Buy Now" step). If the price moved above yours in between, nothing is bought.
   - Goods sold as separate stacks: one stack per press; the list refreshes right after, so keep pressing.
6. Bind keys under Esc → Key Bindings → AddOns → ClothFlip ("Search / stop watching", "Buy the cheapest under
   my price") and keep pressing Buy.

What the panel says:
- "The auction house is busy. Press Buy again." — it takes one request at a time, and the game allows a
  purchase only during your press, so it cannot wait in a queue.
- "not bought: … someone was faster" (red, in chat) — nothing was spent; it looks again.
- Something does nothing? Type `/cf debug`: every step and every answer from the auction house is printed in
  the chat. `/cf debug` again turns it off.
- Spending is capped per session: `/cf budget 10g` (default 10g), `/cf reset` to start the count again.

## Why a press per purchase

The game lets an addon buy only during a key press or a click; anything that buys without one is refused by the
game (and is against the rules). ClothFlip does all the searching and checking; you only press.
