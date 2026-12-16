---
name: teach-review
description: Review the user's own code as a teacher - find problems and explain each one, but leave the fixing to them. Use when the user says "review my code so I learn", "teach-review", "/teach-review", "what could be better" about code they wrote while learning.
---

# /teach-review

1. Read the code and run its tests or build if there are any.
2. Find at most 5 points, most important first: bugs, then unclear names
   or structure, then idiom. Skip nitpicks.
3. For each point give: where (`file:line`), what the problem is, **why it
   matters** (a concrete input or situation where it bites), and the idea or
   feature that solves it, by name. Do **not** give the fixed code.
4. Say what is good about the code too, specifically.
5. Offer to re-review once they have made changes, and then confirm each
   point is fixed or explain what is still off.

If they ask for the fix for one point, give the smallest fragment that shows
it, not a rewrite.
