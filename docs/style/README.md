# ClothFlip shared look

**Status:** approved, and built in version 2.7.0. The last test, in the game, is still open.

All ClothFlip windows use the look of the approved [Statistics](../statistics/README.md) page. The addon draws
each window from the same small set of parts. This change does not add, remove or move a function.

## 1. The parts

One file, `ClothFlip/Components.lua`, contains all colours, fonts and parts. A window takes its parts from this file. A
window must not set its own colour, font or border. To change the look of the full addon, we change one file.

![The parts: buttons, text box, check box, item, info box, rows and colours](parts.png)

| Part | Use | Status |
|---|---|---|
| Text | All text, in three sizes and one plain font | Built in 2.6.0 |
| Button, button group | Actions, and a selection from two or more options | Built in 2.6.0 |
| Item icon | The real game icon of an item, with the colour of its quality | Built in 2.6.0 |
| Info box | One value with a label | Built in 2.6.0 |
| Dropdown list | A selection from a list of items | Built in 2.6.0 |
| Table | Rows with columns, icons and pages | Built in 2.6.0 |
| Chart | Bars for profit and loss | Built in 2.6.0 |
| Question | A Yes or No question before a deletion | Built in 2.6.0 |
| Window | Frame, title bar and close button | Built in 2.7.0 |
| Settings page | Title, short text and content | Built in 2.7.0 |
| Text box | A price, a number or an item. It saves while you type, and Escape cancels the change | Built in 2.7.0 |
| Check box | An option that is on or off | Built in 2.7.0 |
| Progress bar | The crafting progress | Built in 2.7.0 |
| Menu | A short list of pages to open, beside what was clicked | Built in 2.8.0 |
| Minimap button | The round button on the edge of the minimap. It opens the menu | Built in 2.8.0 |

**Colours have one meaning.** Gold is a title or an action. White is a value. Grey is a label. Green means "buy now" or a
good price. Red text is a loss or an error.

## 2. The windows

### Panel and reagent list at the auction house

The left panel shows a price that you can buy. The middle panel waits. The right window is the reagent list.

![The auction house panel when it can buy, when it waits, and the reagent list](ah.png)

- The item and each reagent have their icon.
- The **Buy** button is green only when a press buys. At all other times it is grey.
- The green pulse, the sound and the warning in the middle of the screen stay as they are now.
- The panel stays where you put it.

### Settings pages: Reagents, Selling, Crafting

![The settings pages for reagents, selling and crafting](pages.png)

### Crafting timer and "What's new"

![The crafting timer and the window with the changes](small.png)

### Sell button at the vendor

This button does not change. You asked for the same look as the junk pouch of the game, and it copies that look.

## 3. How the look stays the same

An automatic test (`spec/style_spec.lua`) reads the code of each window. It fails if a window sets its own colour, font or border. Thus the
look stays the same when we add a function.

## 4. What does not change

- Each function, command, key binding and saved setting.
- The text on the buttons, and the size of the panel at the auction house.
- The chat messages.

## 5. Differences from the pictures

- The reagent list also shows the source of each price: your maximum, your sell price or the market.
- The panel at the auction house also shows the next purchase.
- The buttons have square corners. The windows have the thin rounded border of the game.
