# ADR-0001: Tactical Realism Pacing & Zero Parachute Flares

- **Status:** Accepted (`v3.0.0`)
- **Owner:** Founder / `ld-historian` / `eng-gameplay` / `eng-ux-av`

## Context
Early prototypes allowed fast arcade movement (including sliding), floating parachute flares that washed out night sightlines, and instant enemy fire regardless of cover or sight cones.

## Decision
1. Enforce deliberate tactical speeds: walk `<= 3.3 m/s`, sprint `<= 5.4 m/s`, prone `<= 1.1 m/s`; remove arcade slide action (retain `Stance.SLIDING = 2` enum value only to avoid breaking saved indices).
2. Remove all parachute flares across every chapter; light `ch01_xa_mat_1977` night monsoon with cool silver-blue moonlight reading enemy silhouettes out to `65m`.
3. Enforce fair enemy perception (`110 deg` front cone, blind through walls/smoke, progressive `detection_meter`, `0.35s` reaction delay) and strict cover discipline (`0` shots while running `> 1.8 m/s`) on both factions.

## Consequences
- Every new chapter, AI tweak, or VFX effect must preserve readable silhouettes without flares and slow cover-to-cover pacing.
