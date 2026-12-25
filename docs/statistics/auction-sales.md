# ClothFlip auction sales: draft specification

**Status:** draft for future approval. It is not part of version 2.5.0. No code exists for this function.

This function adds sales in the auction house to the [statistics](README.md). It uses the same history, page and
calculation rules. This document describes only the differences.

## 1. Example

| Step | Quantity | Result |
|---|---|---|
| Buy Silk Cloth with ClothFlip | 100 pieces | You spend 1g 90s |
| Sell in the auction house for 2s 50c each | 100 pieces | The buyer pays 2g 50s |
| The auction house keeps 5% | | 12s 50c |
| Collect the money from the mailbox | | You receive 2g 37s 50c |
| **Profit** | | **2g 37s 50c − 1g 90s = 47s 50c** |

The example does not include a deposit. See rule 4.

![Day view of an auction sale: bought, sold by auction, received, profit](auction-silk.png)

## 2. What ClothFlip records

| Event | When ClothFlip records it | Data |
|---|---|---|
| **Listed** | You put an item for sale, and the game confirms it | Item, pieces, price, deposit |
| **Sold by auction** | You collect the money of a sale from your mailbox | Item, pieces, price, auction cut, money received |
| **Returned** | You collect an item that did not sell, or that you cancelled | Item, pieces |

- ClothFlip records only items that are in its stock: materials that you bought with ClothFlip, and products from them.
- ClothFlip does not record the name of the buyer.
- You can list the item with the game, with Auctionator, or with a different addon. ClothFlip does not list items.

## 3. Calculation rules

1. **Earned** is the price that the buyer paid, minus the auction cut. ClothFlip reads both values from the mail. It does
   not calculate the 5%.
2. **Profit** is the money earned, minus the cost of the pieces that you sold. The oldest pieces are used first.
3. **The day of the sale** is the day when you collect the money. The mail does not give an exact time for the sale.
4. **Deposit.** A sale returns the deposit, so the deposit does not change the profit. If the item does not sell, you
   lose the deposit. ClothFlip subtracts a lost deposit from the profit on the day when you collect the item.
5. **Listed pieces** stay in **Not sold yet** until you collect the money.
6. **One mail counts one time.** If you open the mailbox again, ClothFlip does not record the same sale again.

## 4. Changes to the page

- The flow shows **Sold by auction** and **Received** when all sales in the period are auction sales.
- If the period has vendor sales and auction sales, **Sold** shows the total. The table has one row for each type of sale.
- The history shows the three new events. The auction cut is in the tooltip.

## 5. Limits

- The money must go through the mailbox while ClothFlip is on. ClothFlip cannot see mail that you collected without it.
- The mail gives the name of the item, but not its number. ClothFlip compares the name with the items in its stock. Two
  items with the same name can cause a wrong record.
- If you collect mail with a different addon, ClothFlip must still see it. We must test this with your mail addon.

## 6. Check in the game before we build it

We do not know yet which mail data WoW Forever gives to addons. `/cf record` must first record these facts, without names
of players:

1. Does a sale mail contain the price, the deposit, the auction cut and the number of pieces?
2. Does the game report when you collect the money of one mail, and of all mail at the same time?
3. Does the game give the deposit when you list an item?

If an answer is "no", we change this specification before you approve it.

## 7. Questions for the future approval

1. Must the sale count on the day when you collect the money? *Recommended: yes.*
2. Must a lost deposit decrease the profit? *Recommended: yes.*
3. Which addon do you use to collect mail, if any?
