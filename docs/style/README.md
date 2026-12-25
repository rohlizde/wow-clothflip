# ClothFlip shared look: draft specification

**Status:** draft for approval. The planned version is 2.6.0. No code for the change of the other windows exists yet.

All ClothFlip windows will use the look of the approved [Statistics](../statistics/README.md) page. The addon will draw
each window from the same small set of parts. This change does not add, remove or move a function.

**Your task:** look at the pictures, then answer the two questions at the end.

## 1. The parts

One file, `ClothFlip/Components.lua`, contains all colours, fonts and parts. A window takes its parts from this file. A
window must not set its own colour, font or border. To change the look of the full addon, we change one file.

![The parts: buttons, text box, check box, item, info box, rows and colours](parts.png)

| Part | Use | Status |
|---|---|---|
| Text | All text, in three sizes and one plain font | Built in 2.5.0 |
| Button, button group | Actions, and a selection from two or more options | Built in 2.5.0 |
| Item icon | The real game icon of an item, with the colour of its quality | Built in 2.5.0 |
| Info box | One value with a label | Built in 2.5.0 |
| Dropdown list | A selection from a list of items | Built in 2.5.0 |
| Table | Rows with columns, icons and pages | Built in 2.5.0 |
| Chart | Bars for profit and loss | Built in 2.5.0 |
| Question | A Yes or No question before a deletion | Built in 2.5.0 |
| Window | Frame, title bar and close button | New |
| Settings page | Title, short text and content | New |
| Text box | A price, a number or an item. It saves while you type, and Escape cancels the change | New |
| Check box | An option that is on or off | New |
| Progress bar | The crafting progress | New |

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

## 3. The work, step by step

Each step is one change that you can test in the game. If a step has a problem, the other windows still work.

1. Add the new parts to `Components.lua`, with tests.
2. Change the settings pages: Reagents, Selling and Crafting.
3. Change the crafting timer and the "What's new" window.
4. Change the auction house panel and the reagent list. This is the last step, because you use these windows to buy.

A new automatic test reads the code of each window. It fails if a window sets its own colour, font or border. Thus the
look stays the same when we add a function.

## 4. What does not change

- Each function, command, key binding and saved setting.
- The text on the buttons, and the size of the panel at the auction house.
- The chat messages.

## 5. Questions for you

1. **Do you approve this look for all windows?** *Recommended: yes.*
2. **Must the Buy button be green when you can buy?** Now it is red with a green glow. *Recommended: yes, because it is
   easier to see.*
