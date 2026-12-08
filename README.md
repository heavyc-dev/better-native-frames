# Better Native Frames

Party and raid frames drawn like your own player frame: the same bar texture,
rounded bronze outlines, gold names and round class icons, so they look like
part of the game instead of blocks from another UI. For WoW Forever.

## What it does

- **Party frames** (Blizzard's raid-style ones): a name strip with class icon,
  role and level; health and power bars with numbers like your own frame.
- **Raid frames**: the same bars and outlines, smaller.
- **Outline colors**: a debuff you can remove, in its type's color; threat
  (yellow about to pull, red has aggro).
- **Small frames**: target of target (right of the target frame), focus
  (where your focus frame is, moved in Edit Mode), pet (left of your frame).
- **Size and layout** are Edit Mode's own settings: set them in the options
  (applied to your Edit Mode layout, with a reload) or in Edit Mode itself.

Everything is still Blizzard's frame underneath: clicks, click casting,
targeting, range fading, auras and the dispel indicator work as before.

## Use

- `/bnf` - options (also Options > AddOns, and the minimap's addon menu)
- `/bnf demo` - every frame where it goes, with made-up teammates
- `/bnf setup` - the setup walkthrough
- `/bnf debug` - what's styled, threat / dispel readability, caught errors

## Develop

`python tests/run.py` (needs `pip install lupa`): every file parses, the toc
is complete, and the addon loads, logs in and runs its options, demo,
walkthrough and apply against a stand-in for the game's API.
