# Changelog

## 0.3.2

- Group icons (raid marks, leader) update once after a burst of roster changes,
  instead of once per change

## 0.3.1

- Fixed an error on the small frames (range fade) in combat, and the same
  hidden-value mistake in four other places: the game's hidden combat values
  are now checked before they are tested, never after

## 0.3.0

- Group buffs: when 3 or more in one party (a raid's subgroup) are missing
  the same buff, their icons cast the group version (Gift of the Wild,
  Prayer of Fortitude, Prayer of Spirit, Arcane Brilliance) if you know it
  and have the reagent. Option to turn it off.
- Rogues: a reminder for each weapon without a poison; click puts on the
  best one in your bags (Instant on the main hand, Deadly on the off hand)
- Target of target and pet can be nudged from their spots (options > Small
  frames)
- Options asked for in a fight (/bnf, the minimap button) open when it ends:
  the game refuses an addon opening Settings mid-combat
- /bnf debug lists any call the game refused, with whether you were in
  combat
- Clients that give no realm name: settings saved per character still work

## 0.2.1

- Raids: frames are looked up by unit instead of checked one by one on every
  health, aura and threat change; threat-list updates are batched
- Apply on one of Blizzard's own Edit Mode layouts copies it into a layout of
  yours ("Better Native Frames") instead of refusing
- Offer to switch to raid-style party frames when the party look is on but
  the portrait party frames are in use
- Reset to defaults (options > Profiles)
- What your class gets from the buff icons: in the Buffs tooltip and the
  walkthrough
- A note in chat (once) when another addon also changes Blizzard's party
  and raid frames, or replaces them with its own; listed in /bnf debug
- /bnf debug shows the version
- Shorter description in the addon list

## 0.2.0

- Buff icons on the party and raid frames: missing buffs you can cast
  (click to cast), or your buffs on them with timers; clickable icons for
  debuffs you can remove; your HoTs with timers. Combat-safe.
- Leader crown and raid marker on the frames
- Grey outline, crest and name when dead or offline
- Incoming heals drawn in the bar texture, in your own frame's colors
- Small frames fade out of range
- Profiles: per character, per talent spec, import / export
- Options button for Blizzard's click casting (works on every frame here)
- Walkthrough step for the buff icons; the demo shows all of the above

## 0.1.0

- Party and raid frames in the native look (from Ironbark UI)
- Dispel and threat colors on the outline
- Target of target, focus and pet frames in the same look
- Options in Blizzard's Settings window; size and layout written to your
  Edit Mode layout
- Live demo, setup walkthrough, addon compartment entry and optional
  minimap button
