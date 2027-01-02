# Drive quests, social actions and chained stories

The Guild already lives on its own: adventurers have drives, traits,
memories, friendships, feuds, grief and vengeance. These three systems let
**you** step into it. All lines and numbers are drafts.

## Drive quests (DriveQuests.gd, data/quests.json)

Once you know someone's drive (chats or rapport, PersonalityManager) and your
rapport reaches 50, "Get involved... > Ask about their drive" offers a quest.
Up to 3 at a time.

| Drive | Quest |
|---|---|
| champion, s_rank, family_name, thrill | beat a floor's guardian with them in your party (your deepest floor +1 or +2) |
| avenge | the same, at the place their drive names |
| protect | the same, with their protege (the lowest-level adventurer in town) along too |
| lost_mentor, knowledge, redemption | search a spot marked (star + note) on a floor's map; "Search here" in exploration |
| wealth | bring 3 of a random material |
| family_debt, quiet_life | bring gold (400 / 250 copper per level) |

Done: their drive is fulfilled (its mods end), +15 rapport, a core
"fulfilled_drive" memory, a thank-you item (rarity 2+), news. Hooks:
GameEvents.floor_cleared (boss), ExploreScene action "quest" (find), Tavern
"Hand it over" (deliver).

## Social actions (SocialActions.gd, data/social.json "actions")

One per adventurer per day, both in town, from "Get involved...":

- Introduce: pairs with |affinity| < 20. Affinity +8 + 6 x chemistry
  (RelationsManager.meeting); a clash sours it.
- Make peace (rivals/feud): chance 30% + (rapport with both)/400 + 15% per
  honorable/kind/loyal one. Success: +35 affinity, +4 rapport each, "made_peace".
  Failure: -3 rapport each.
- Take a side: -10 affinity between them, +8 rapport with them, -10 with the
  rival, who gets a "sided_against_me" grudge (MemoryManager.grudge, so they
  can turn up as a saboteur on an expedition).
- Call out a bully (a "bullied_me" memory in the last 30 days): +8 rapport,
  -6 with the bully. A cowardly bully, or one below your level, is cowed for
  good (TemperamentManager skips their bullying); otherwise "shamed_me".

## Chained stories (StoryManager.gd, data/stories.json)

Triggers: quest_done:<drive> (or quest_done:*), social:<introduce|peace|side|defend>,
vengeance (someone sworn on a dungeon with rapport 30+, checked daily),
vengeance_npc (sworn on another adventurer), and drama:<romance|breakup|
company|brawl|hardens|mourning|widowed|withdraws|jealous|slandered|ambushed|
snapped> from DramaManager, for whichever of the two you know
better once your rapport reaches 25. A trigger can have variants
("key#2"), picked at random. At most 12 open, one per person per trigger;
a choice left waiting 30 days past due is dropped (a step's on_expire
effects then apply); the same trigger for the same person rests 30 days. Steps can wait for
someone away on a job (requires in_town).
Steps are due after a delay. Steps with choices wait at the Tavern
("Stories (N)" button); others resolve by themselves. Effects cover rapport,
affinity, traits, levels, gold, materials, memories, retiring, cowing a
bully, clearing vengeance, story quests (through DriveQuests), news and the
Chronicle (so they reach your Legend).

Stories so far:

- Lost mentor: the journal names the killer: hunt it (story quest, ends
  with them Honorable) or let the dead rest.
- Knowledge: the tome whispers: burn it (rapport down) or let them keep it
  (+2 levels, Aloof).
- Quiet life: they retire to the farm, then 5 crates of materials, weekly.
- Family debt: paid back twice over, 20-30 days later.
- Wealth: buy into a caravan (stake 300/level): 65% it pays double.
- Redemption: they become Loyal.
- Protect: the protege levels up and grows close to them.
- Any other drive: a Chronicle line.
- Peace: if it held, they take a job together (+15 affinity).
- Taking a side: the rival badmouths you: apologise or stand by it.
- Calling out a bully: if they weren't cowed, they come back: face them
  (chance by level) or let it go.
- Vengeance: go with them (story quest at that dungeon) or talk them down.
- Champion: a ranking bout before the Guild: train with them first (better
  odds, they turn Boastful) or let them go alone (they may get hurt).
- S-Rank: sell their deep map to the Guild, or keep it secret and later go
  past the edge of it together (story quest +2 floors).
- Avenge: when it's over they're empty: sit with them (Kind) or push them
  on (Ambitious, or Aloof if it goes wrong).
- Family name: dinner with the family, then the lost family blade (find
  quest), then a reward.
- Thrill: something worse: go with them (+3 floors), talk them down, or
  let them go alone (and maybe come back hurt).
- Redemption (variant): meet the family of the one they left behind.
- Family debt (variant): the collectors want interest: fight or pay.
- Introduce: if they hit it off (affinity 30+, both single), nudge them
  together, which can become a romance.
- Romance: stand witness at their handfasting, or pay for the feast.
- Breakup: comfort them, stay friends with both, or take their side.
- Company: pay for their banner.
- Brawl: train the loser for a rematch (an actual fight), or help them
  let it go.
- Grief hardens someone: reach out and maybe undo the trait it gave them.
- Vengeance on an adventurer: stand with them (a fight), talk them down,
  or warn the target.
- Mourning (a close friend died): pay for the wake, or raise a cup.
  Variant: the dead friend's unsent letter, addressed to you.
- Widowed: go through their partner's things with them; weeks later they
  either recover or go Aloof.
- Grief makes them leave: they come to say goodbye first (7 days). Ask
  them to stay (chance by rapport) or give your blessing; ignore it and
  they leave without a word.
- Jealous (the yandere's weekly jealousy): reassure them, keep away from
  the one they envy, or tell them it's none of their business.
- Slandered (jealous gossip): set the record straight, or tell them who
  it was (a grudge, and a fight).
- Ambushed with no culprit: ask around; if you find out, they remember.
- Snapped (the jealous one turned on you): try to reach them (low odds,
  brings them back) or report them to the Guild.

## Ideas for later

- More variants per drive and per drama.
- Rumours (RumorManager) spread what you did; the bard sings it.
- Quests from adventurers who dislike you (a test, a dare).
