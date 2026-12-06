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
3. Press **Scan**, then **Buy** once for each deal. Each press buys at most one auction.
   On the newer auction house, cloth is bought as one quantity: the first press asks for a price, the
   second press confirms it.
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
