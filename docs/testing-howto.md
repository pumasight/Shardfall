# How to test a Shardfall build (2 minutes to learn)

1. Start the game. Press **Ctrl+T** (or title screen > Tests, or Esc menu > Tests).
2. The card opens on **NEW SINCE YOU LAST TESTED**, newest fixes of things you reported first. The header says how many and about how many minutes. "Show everything" lists the older ones too.
3. Press **Start it** on one item. The game loads the right mission with a fixed seed, and a small strip stays in the bottom-left corner with *Try* and *Expect*.
4. Play for a minute, then answer without leaving the game:
   - **F6** = Pass (item leaves the list)
   - **F7** = Broken: type one line, Enter. The game attaches time, mission, build, a screenshot, a report folder and a save snapshot by itself.
   - **Can't tell** / **Skip** (buttons): the item stays on the list for later.
   - **F8** = Report something else: for anything not on the list; same attachments.
5. Ctrl+T (or the strip's *List* button) goes back to the card. When every new item is answered the round is finished and the next card only shows what is newer.

While the strip is showing, F6/F7/F8 do this instead of away mode / break truce / quickload.

What the job does: reads `reports/test-results.md`, makes a FIX item from each Broken or free note (attachments linked), fixes it, bumps the objective so it comes back to you, and writes `reports/test-round-N.md` ("Ready to play?" matches the hand-over line). Objectives you passed after a fix go into `data/regression_set.json`; if their check fails later the objective reopens for you.
