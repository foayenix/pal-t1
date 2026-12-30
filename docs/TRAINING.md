# How PAL decides

This page explains the training rules in `lib/services/training/` and `lib/services/reminders/`. Each rule says where it comes from. "Rule of thumb" means that coaches use it widely, but no study fixes the exact number.

Everything here runs on the phone. No AI picks weights, reps or sets.

| Question | Decided by | Code |
| --- | --- | --- |
| Which exercises, sets and reps go in the week | The person's days, equipment, time and goal | `plan_builder.dart` |
| What to lift next time | The training log | `progression.dart` |
| Whether two days get in each other's way | The plan | `volume.dart` |
| When to say something on Today | The training log and the plan | `coach.dart` |
| When the phone reminds | The training log and the plan | `reminder_plan.dart` |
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

## When the coach speaks up

The card on Today says one thing at a time, the first of these that applies. All of it is a rule of thumb.

| What the log shows | What the coach says |
| --- | --- |
| At least 5 days and 2 planned days without a workout | Do the next workout and do not make up for the rest. Two exercises are enough |
| PAL takes 10% off one or more lifts in this workout | This is the run-up, not a step back |
| A lift in the plan without a better estimate for 6 weeks and 6 sessions | See below |
| Less than 60% of the planned workouts in the last four weeks | Plan fewer days |
| The last workout had a best ever estimate, 5% or more above the start | Keep going |

A lift that stands still gets advice in this order. Fewer than 70% of the planned workouts: train more often first. Called easy twice in the last three workouts: take the weight that PAL asks for. Otherwise: trade it for a similar lift for six weeks, and look at sleep and food.

A break of more than four weeks starts a lift over. So a best from before a break does not count as standing still. The coach says at most one thing a day. "Not now" keeps a remark away for two weeks, and the coach can be turned off under You.

## When the phone reminds

Off until someone turns it on. A phone shows a reminder without asking PAL whether the person trained. So PAL writes the next five ahead for the case that nobody trains, and writes them again after every workout and every time it is opened. The rules are in `lib/services/reminders/reminder_plan.dart`. All of them are rules of thumb.

| Training days missed since the last workout | What the phone says |
|---|---|
| None | The name of the workout, on the training day |
| One | The same workout on the next training day, with nothing to make up. If that is more than a day away, also on the day after the missed one |
| Two or more | How long it has been, and to do only the first two exercises |

The fifth says that it is the last, and then PAL is quiet until someone opens it. A day that is trained stays quiet, also when the workout was not from the plan. Without another choice the time is an hour before most of the last ten workouts, or 17:00 as long as there are fewer than three. An iPhone is on time. Android can be up to an hour late, because it bundles such things to save battery.

## Workouts from another app

They count like workouts in PAL, so the first weights come from them. After more than four weeks away the 20% from the table above applies. A name that PAL does not know for sure is left out until the person says which exercise it is, because a wrong match would put a weight on another lift.

## Height, weight and BMI

They change nothing in the plan. BMI is shown because people ask for it, with a note that it cannot tell muscle from fat. Body weight is used for pull-ups, dips and the like, where the body is part of the load, and to show the main lifts as a multiple of it.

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
