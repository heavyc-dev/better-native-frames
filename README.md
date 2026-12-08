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
- **Buff icons**, your choice of: an icon for each of your buffs someone is
  missing (click it to cast), or the buffs you have on them with timers. Plus
  a clickable icon for a debuff you can remove, and your HoTs with timers.
  Several in a party missing the same buff get the group version; rogues
  get a poison reminder per weapon.
  They keep working in combat.
- **Small touches**: leader crown and raid marker, grey when dead or offline,
  incoming heals drawn like your own frame's, small frames fade out of range.
- **Profiles**: shared by your characters, one per talent spec if you like,
  and import / export as one line of text.

Everything is still Blizzard's frame underneath: clicks, click casting,
targeting, range fading, auras and the dispel indicator work as before.

## Use

- `/bnf` - options (also Options > AddOns, and the minimap's addon menu)
- `/bnf demo` - every frame where it goes, with made-up teammates
- `/bnf setup` - the setup walkthrough
- `/bnf export`, `/bnf import` - your settings as text
- `/bnf debug` - what's styled, threat / dispel readability, caught errors

## Develop

`python tests/run.py` (needs `pip install lupa`): every file parses, the toc
is complete, and the addon loads, logs in and runs its options, demo,
walkthrough, buff icons (and combat's fixed slots), profiles, import / export
and apply against a stand-in for the game's API.
