# Store listing

Draft texts and where they go. Every sentence describes something the app does today. Keep it that way: no promises about results, and no "proven" or "accurate", because neither has been measured.

## Both stores

**Name** (30 characters at most)

```
Point and Lift: Gym Plan
```

**Description** (4,000 at most)

```
Point your camera at a machine. Point and Lift tells you what it is, shows you how to use it, and says what to do on it in today's workout.

A PLAN FOR YOUR DAYS
Say which days you train and what each day is for, such as arms and shoulders on Monday and back and arms on Tuesday. You get exercises, sets, reps and rests that fit your equipment and your time. Compound lifts come first. When two days train the same muscles back to back, the app tells you.

IT KNOWS WHAT TO LIFT NEXT
Log your sets with one hand. After every workout the app works out the next weight and the next reps from what you did, and says why. If you get stuck or have been away, it takes some weight off so you can build back up.

A NUDGE WHEN YOU WANT ONE
Turn on reminders and your phone tells you on training days what is next, at a time you pick. Miss a day and it reminds you again, with nothing to make up.

SEE YOUR YEAR
Take progress photos from the same spot, with an outline to line up with. Slide between then and now, or play the whole year. Next to it you see how your lifts and your weight changed.

CHECK YOUR PLAN
After four weeks you can compare your photos, by yourself or with AI. After eight, the app can suggest more sets for an area that stays behind. You decide.

PRIVATE
No account. No ads. No tracking. Your plan, your log and your photos stay on your phone. A photo leaves it only when you scan a machine or ask for an AI comparison, and only after you agreed to that. You can save everything in one file and move it to a new phone.

GOOD TO KNOW
The app uses AI to name equipment and compare photos. AI can be wrong, so check that the name fits before you load weight. For people of 18 and older. This is not medical advice. Ask your doctor first if you are pregnant, injured or have a health problem.
```

**Website:** `https://your-domain`

**Privacy policy:** `https://your-domain/privacy`

## Google Play only

**Short description** (80 at most)

```
A gym plan that adapts to your lifts. Scan machines and see your year in photos.
```

**Pictures:** `play-icon.png`, `play-banner.png` and the five in `android/`.

**Category:** Health and Fitness

## App Store only

**Subtitle** (30 at most)

```
Scan machines, lift smarter
```

**Keywords** (100 at most, the name already counts)

```
workout,log,tracker,strength,muscle,exercise,machine,scanner,progress,photo,sets,reps,split,compound
```

**Pictures:** the five in `iphone/`. App Store Connect says which sizes it wants now.

**Category:** Health and Fitness

**Support address:** `https://your-domain/support`

**Notes for the reviewer**

```
No login is needed. The scan button is the orange one in the middle. It asks for permission before the first photo is sent and names the company that receives it (Anthropic). You can scan any photo of gym equipment from the photo library, and every scan can also be done from a list. AI photo comparison appears under Progress, Photos, once there are photos from two days that are at least four weeks apart. Photos can be added from the library with their own dates.
```

## TestFlight

For the first test, while the scanner is off. When `PAL_API_URL` is set in `release.json`, add that people can scan a machine.

**Beta app description**

```
Point and Lift plans your training week and tells you what to lift next. Say which days you train, log your sets, and it works out the next weight and reps from what you did and says why. You can take progress photos, look up how a machine works, and bring your workouts from Strong, Hevy or FitNotes. No account, and what you record stays on your phone.
```

**What to test**

```
Set up your week and log a real workout in your gym. Tell us:
- where you got stuck or did not know what to tap
- when a suggested weight was too heavy or too light, and for which exercise
- whether the reminder came at the time you picked

Take a picture of the screen and share it from TestFlight, or write to us.
Recognising a machine from a photo is not switched on yet. The orange button opens a list instead.
```

**Feedback email:** the address for PAL

**Privacy policy:** `https://your-domain/privacy`

**Notes for the review**

```
No login is needed. Tap "I'm 18 or older, start", answer the questions, and tap Start workout on the Today tab. The orange button in the middle opens a list of gym equipment. Recognising equipment from a photo is switched off in this build, so no photo leaves the phone.
```

## About the pictures

`flutter test tool/build_screenshots.dart` makes them from the real screens. The training data in them is made up, and the progress photo is a drawing. Photos of a real person would show the app better. Use them only with that person's written permission.
