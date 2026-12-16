# Lean proof: the sum of the first n odd numbers

$$1 + 3 + 5 + \dots + (2n-1) = n^2$$

A proof by induction in Lean 4, using only the core library: no Mathlib, so nothing large to download.

**Uses:** Lean 4 (installed with elan) and the Lean 4 extension. Optional: Paperproof.

## Run it

1. Open this folder in Antigravity. The Lean 4 extension reads `lean-toolchain` and, if needed, offers to install that Lean version through elan.
2. Open `SumOdd.lean`. `#eval sumOdd 5` should show `25`, and the theorem should have no red underline.
3. Put the cursor on each line of the proof and watch the goal change in the Infoview.
4. From a terminal in this folder, `lake build` checks the whole file.

## Seeing code and Infoview side by side

The Infoview opens on the right, where Antigravity's agent chat also lives. To give it the room, hide the chat pane with **Ctrl+Alt+B** or the chat icon in the top bar, and press it again to bring the chat back.

## Paperproof

Paperproof draws the proof as a tree of goals and hypotheses. With the Paperproof extension installed (tested with version 3.2.0), open its panel and put the cursor inside the proof; this example needed no change to `lakefile.toml`. If your version of Paperproof shows nothing, check its README for a `require` entry to add.
