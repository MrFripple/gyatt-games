# Bug: Tutorial pacing trough — Steps 7-11 feel like a checklist, not a story

## Severity — **Medium** — Not a functional bug but significantly impacts player retention/impression of tutorial quality.

## Symptom
Between the first battle (Step 6) and the skills battle (Step 12), there are 5 consecutive steps where Holland becomes a GPS voice giving navigation directions with no narrative thread:
- Step 7: "Pro tip — 10-pulls are efficient..."
- Step 8: "Now do a 10-pull!"
- Step 9: "Head to Collection tab"
- Step 10: "Tap any character. You'll see element, class, stats..."
- Step 11: "Time to fight with a full team!"

Holland's personality disappears. The player feels they're completing a UI walkthrough, not experiencing a story.

## Root Cause
No narrative bridge connects the team-building steps. Holland's dialogue in steps 7-11 is purely instructional with no character, humor, or foreshadowing.

## Category — frontend

## Fix
**Add one narrative bridge dialogue** between Steps 8 and 9 (after 10-pull, before Inventory visit):

> "Excellent recruits! You're building a real army now. But we need to understand them better — knowledge is power in the Dead Zone. Let me show you how to develop them into true powerhouses."

This reframes the Inventory visit as character development, not bureaucracy.

**Optional:** Add a Holland personality line after the 10-pull (Step 8 post-dialogue):
> "Ha! Look at that haul. You know, when I first started, I couldn't pull a Common to save my life. You've got real talent, Necromancer."

**Size estimate: Small** (1 file — tutorial.ts, add 1 step + shift indices)

## Relevant Files
- `zombie/apps/mobile/src/stores/tutorial.ts` — Step definitions

## Discovered By
Tutorial Narrative Review Agent — 2026-02-18
