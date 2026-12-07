# ClothFlip

A World of Warcraft Classic (Forever) addon. It finds cloth on the auction house that is worth more than
it costs, and buys the cheapest such auction with **one press**, in place of choosing it in Auctionator
and then pressing OK in the pop-up.

An auction is "worth it" when its price per piece is at most the higher of:
- what one piece fetches at a vendor, raw or made into the best-paying bandage, less a margin (5%), and
- a resale price you set yourself for that cloth.

## Install

Copy the `ClothFlip` folder into `/Applications/World of Warcraft/_forever_/Interface/AddOns/` and enable it
at the character screen.

## Use

1. Open the auction house. The ClothFlip panel appears on its right (drag it anywhere).
2. Pick the cloth with `<` `>` (Linen, Wool, Silk, Mageweave, Runecloth).
3. Press **Scan**, then **Buy** once per deal. Each press buys one auction, cheapest per piece first, and the
   list is searched again after every buy, so the next press acts on what is listed now. Holding nothing to buy,
   a press just looks again. If the auction house sells the cloth as one quantity instead of separate stacks, the
   first press asks for a price and the second confirms it.
   - "The auction house is busy. Press Buy again." — it takes one request at a time; the game lets a purchase
     happen only during your press, so it cannot wait in a queue. Press again.
   - "Cheapest … is X a piece, over your Y" — nothing is cheap enough. Set what you are willing to pay:
     `/cf resale silk 3s90`.
   - "not bought: … someone was faster" (red, in the chat) — the money is not counted; the list refreshes.
4. Bind keys under Esc → Key Bindings → AddOns → ClothFlip ("Scan for cloth deals", "Buy the next cloth
   deal") to do it from the keyboard.

## Settings (`/cf`)

| Command | |
|---|---|
| `/cf` | the current limit and why, and what you spent |
| `/cf cloth silk` | which cloth to look for |
| `/cf resale silk 3s50` | buy silk up to 3s 50c a piece to relist it (`off` to clear) |
| `/cf budget 10g` | most to spend per session (default 10g); `/cf reset` starts the count again |
| `/cf margin 5` | how far under the vendor value to buy, in percent |
| `/cf bandages off` | ignore bandage value (if you can't make them) |

## Why one press and not none

The game lets an addon buy an auction only during a key press or a click; that is how Blizzard keeps
buying in the player's hands, and anything that buys without one is refused by the game (and is against
the rules). So ClothFlip does all the choosing and checking, and you only press.
