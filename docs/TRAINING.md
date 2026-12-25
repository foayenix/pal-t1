# How PAL decides

This page explains the training rules in `lib/services/training/`. Each rule says where it comes from. "Rule of thumb" means that coaches use it widely, but no study fixes the exact number.

Everything here runs on the phone. No AI picks weights, reps or sets.

| Question | Decided by | Code |
| --- | --- | --- |
| Which exercises, sets and reps go in the week | The person's days, equipment, time and goal | `plan_builder.dart` |
| What to lift next time | The training log | `progression.dart` |
| Whether two days get in each other's way | The plan | `volume.dart` |
| Whether an area needs more sets | Photos and the training log together | `check_in_rules.dart` |

## What to lift next time

PAL uses double progression. First you add reps. When every set reaches the top of the range, you add the smallest weight your gym has and start again at the bottom of the range.

| What the log shows | What PAL does | Source |
| --- | --- | --- |
| Every set reached the top of the range | One step heavier, back to the bottom of the range | Research [1], [2] |
| Every set reached the top and felt easy | Two steps heavier, if that is at most 10% | Research [1] for the limit |
| Every set in the range and it felt easy | One step heavier, if that is at most 10% | Rule of thumb |
| Every set reached the top, but it took everything | The same again once | Rule of thumb |
| In the range, not at the top yet | Same weight, one more rep | Research [2] |
| The next step is a jump of more than 10% | Up to 5 extra reps first | Rule of thumb |
| Below the range once | Same weight | Rule of thumb |
| Below the range twice in a row, or far below it | 10% lighter | Rule of thumb |
| Three sessions at one weight without an extra rep | 10% lighter, then build back up past it | Rule of thumb |
| More than 14 days away | 10% lighter | Rule of thumb |
| More than 28 days away | 20% lighter | Rule of thumb |

The advice of the American College of Sports Medicine is to add 2 to 10% once someone can do one or two reps more than planned [1]. In a study that compared adding weight with adding reps, both worked equally well [2]. That is why PAL can use reps to bridge the gap when a gym only has big steps.

## How many sets

A muscle's sets are counted per week. An exercise is a full set for the muscles it is for and half a set for the muscles that help. A row is one set for the back and half a set for the biceps. In an analysis of many studies, this way of counting predicted growth best, and each extra set added less than the one before [3].

| Experience | PAL plans about | Useful range shown in the app |
| --- | --- | --- |
| New | 10 sets a week | 8 to 14 |
| Trains regularly | 12 | 10 to 18 |
| Experienced | 15 | 10 to 20 |

Muscles grow better with 10 or more sets a week [4]. The upper ends are a rule of thumb. The time you have per session can keep a plan below these numbers. The app then shows it.

## Which exercises, and in which order

Every exercise in `assets/data/exercises.json` is marked as compound (it moves more than one joint) or single-joint, with the muscles it is for and the muscles that help.

1. Each area you ask for gets at least one exercise, and starts with a compound lift. The exception is arms on a day that also trains back: a press there would tire the chest instead.
2. After that PAL adds whatever covers most of what is still missing, until your time is up.
3. Compound lifts come first, then single-muscle work, then calves, then core.
4. The area you name first goes first.

People gain the most strength in the exercises they do first. For muscle size the order makes no difference [5]. So rule 3 is about strength and safety, and nobody has to feel bad about swapping two exercises.

For strength, heavier weights work best: 80% or more of what you can lift once, for 2 to 3 sets, at least twice a week [4]. With "Get stronger" as the goal, a day starts with one or two heavy lifts of 3 to 6 reps, or 5 to 8 for someone new.

## Two days next to each other

PAL warns when two days in a row train the same muscle directly with 3 or more sets each and 8 or more together. It offers an order with more rest if there is one. This is a rule of thumb.

If you keep the order, PAL shares the week's sets between the two days. For "arms and shoulders" followed by "back and arms", the first day gets more triceps, because pressing already uses them. The second gets more biceps, because pulling already uses those.

## What photos can and cannot change

A photo cannot show how strong someone is. So photos never change weight or reps. They can only add sets, and only after a person says yes.

PAL suggests two more sets for an area when all of these are true:

- The photos are at least 8 weeks apart.
- The person sees no change in that area. A photo comparison by AI can help, but the person's own answer counts.
- They did at least 70% of the planned sessions. Otherwise more sets are not the answer.
- Their lifts for that area went up by less than 5%. PAL compares the best of the first two sessions with the best of the last four, so a lighter week that PAL asked for does not count as losing strength.
- The area is not already near the top of the useful range.

It suggests at most two changes at a time.

The 8 weeks are a cautious choice. In one study, beginners' thigh muscle grew about 10% in ten weeks of training, measured with ultrasound [2]. That is hard to see in a photo, and people with more experience grow more slowly.

## What PAL does not know

It does not see form, and it does not know about sleep, food, illness or pain. The app says so, and tells people to see a doctor before they start if they have a health problem.

Nobody has tested yet whether PAL's plans give better results than other plans. Do not claim that in a store listing.

## Research

According to PubMed:

1. American College of Sports Medicine. Progression models in resistance training for healthy adults. 2009. <https://doi.org/10.1249/MSS.0b013e3181915670>
2. Chaves and others. Adding weight compared with adding reps. 2024. <https://doi.org/10.1055/a-2256-5857>
3. Pelland and others. Weekly sets and sessions, and how to count sets that train a muscle indirectly. 2026. <https://doi.org/10.1007/s40279-025-02344-w>
4. American College of Sports Medicine (Currier and others). Resistance training for muscle and strength, an overview of reviews. 2026. <https://doi.org/10.1249/MSS.0000000000003897>
5. Nunes and others. Which exercise comes first. 2021. <https://doi.org/10.1080/17461391.2020.1733672>
