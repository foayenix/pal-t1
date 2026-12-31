# Launch checklist

What is left between this repository and an app in the stores. Store rules were checked on 23 December 2026. Rules change, so open the links before you submit.

Do it in this order. Steps 1 to 3 decide things that everything after them needs.

## 1. Decide these first

- [ ] **App id.** It is `com.pointandlift.app`, and neither store lets you change it after the first upload. It can stay: people only see it in the web address of the Google Play page. An id is usually a domain turned around, so if you plan to buy one, decide now. It stands in `android/app/build.gradle.kts` (twice), in the folder and first line of `MainActivity.kt`, and in `ios/Runner.xcodeproj/project.pbxproj`.
- [ ] **Name.** Search the stores and the trademark registers of the countries you start in for "PAL" and "Point and Lift". "PAL" is a common name, so use "Point and Lift" in the listing.
- [ ] **Publisher.** A name and an email address that you are willing to show in public. Both go on the website and into the privacy policy. Testers write to that address.
- [ ] **Developer accounts.** Google Play and Apple each need one. If you open a personal account with Google, read step 5 now, because it adds at least two weeks.

## 2. Put the website and the server online

Both are in `server/`. [server/README.md](../server/README.md) explains how to run them.

The website comes first, because it finds the testers that step 5 asks for. It needs no AI key, so all it costs is the domain and the hosting.

- [ ] Host `server/` on your domain and set `PAL_PUBLISHER` and `PAL_CONTACT_EMAIL`. The website is off until there is a publisher. Until there is an address, it takes no testers and search engines are told to leave it out.
- [ ] Open it on a phone and on a computer. Send yourself a message with the button for testers.
- [ ] Open `https://your-domain/privacy` and `https://your-domain/support`. The store forms ask for these addresses.

The scanner and the AI photo comparison need the same server with a key. Everything else in the app works without it.

- [ ] **Host.** The privacy policy promises that people's photos train no AI, so check your host's terms before the first photo goes through it. On Vercel's free plan, for example, training with your content is on until you turn it off in the team settings, and the [terms](https://vercel.com/legal/terms) (section 3) leave open whether visitors' photos count. That plan is also only for "personal or non-commercial use" (section 4). It can do for the website alone, with the setting off. For the scanner, take the paid plan, where it is off from the start, or another host.
- [ ] Create an API key in the Claude Console, only for PAL, and set a monthly spend limit there.
- [ ] Set `ANTHROPIC_API_KEY`. On a host that runs several copies, such as Vercel, also set the two Upstash variables, or the daily limits do not hold.
- [ ] Open `https://your-domain/health`. It must say `"recognition": true`.

**What it costs.** These are estimates, nobody has measured them yet. With the default model a scan is about 2 cents and a photo comparison up to 10 cents. The server stops after 500 requests a day (`PAL_DAILY_TOTAL`), so a day costs at most about 50 dollars, or 10 dollars if all of them are scans. A smaller model costs about a fortieth. Measure it before you switch, see the next step.

## 3. Measure the scanner

Nobody has tested yet how well the scanner names equipment. A wrong name sends someone to a machine with the wrong instructions, so do this before any tester gets the app.

Run it on your own computer, so that the API key stays there.

- [ ] For a first look, sort some photos from [this collection](https://huggingface.co/datasets/suc1dalspinach/Gym_machines_Image_dataset) into `server/eval/photos/<equipment id>/` and run `node --env-file=.env scripts/eval.ts eval/photos` in `server/`. Check its labels by eye, some are wrong. Use these photos for nothing but this test: they seem to come from shops and gym websites.
- [ ] The Claude Console then shows what those requests cost. Divide it by the number of photos: that is the price of a scan.
- [ ] Take about 100 photos of your own in two or three gyms: different brands, bad light, people in the way, and some equipment that is not in PAL's list. Pictures from shops are easier to name than these. Run it again with them.
- [ ] Look at "sure but WRONG" first. Aim for 1 in 100 or fewer. If it is higher, improve the `looks` texts in `assets/data/equipment.json` for the pairs it mixes up, and run it again.
- [ ] Run it again with a smaller model in `PAL_MODEL` and compare.

## 4. Build the app

`release.json` holds what goes into every build for a store. None of it is a secret, and all of it can be read in the app.

| Setting | What it does |
| --- | --- |
| `PAL_PUBLISHER` | The name in the privacy policy |
| `PAL_CONTACT` | The address in the privacy policy and behind "Write to us" under You. Fill it in before anyone outside your team gets the app |
| `PAL_API_URL` | The server from step 2. Leave it empty until its `/health` says `"recognition": true`. Without it people pick a machine from a list and the app says so. With it and without a key on the server, every scan fails |

### Android

Make the key that signs your uploads. Keep the file and its password somewhere safe outside this repository.

```bash
keytool -genkey -v -keystore ~/pal-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties`. Git ignores it.

```properties
storeFile=/full/path/to/pal-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

```bash
flutter build appbundle --dart-define-from-file=release.json
```

Without `key.properties` the build is signed with a debug key, which Google Play refuses.

### iPhone

Only a Mac can build it. Xcode 27 [runs only on Macs with an Apple chip](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes), and it [needs](https://developer.apple.com/support/xcode/) macOS 26.6 or later and an iPhone with iOS 17 or later. After every change to the app, GitHub's Macs build it and walk through it on a simulated iPhone (`.github/workflows/iphone.yml`). They do not sign it, and a simulated iPhone has no camera. So try it on your own phone first:

1. Install Xcode from the App Store and open it once. When it asks for platforms, tick iOS. Add your Apple account under Xcode > Settings > Apple Accounts.
2. Make this Xcode the one that other programs use:

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -runFirstLaunch
```

3. In the folder of this repository, open the iPhone project:

```bash
flutter pub get && open ios/Runner.xcworkspace
```

4. Click Runner at the top of the list on the left, then Signing & Capabilities, and choose your team. It may be behind a button called Set Up Signing. If Xcode says that `com.pointandlift.app` is not available, type an id of your own.
5. Connect the phone, unlock it, tap Trust and choose it at the top of the Xcode window. Now the phone has a new switch: Settings > Privacy & Security > Developer Mode. Turn it on, restart, and confirm.
6. Put the app on the phone. Use this command and not the play button in Xcode. A build made with that button, or without `--release`, only opens while a computer starts it.

```bash
flutter run --release
```

The Mac asks whether `codesign` may use a key. Type the Mac's password and choose Always Allow. If the phone does not trust the app, allow it under Settings > General > VPN & Device Management.

The same command installs an update, and what you recorded stays. With a free Apple account the app [stops opening after 7 days](https://developer.apple.com/support/compare-memberships/) until you install it again.

### TestFlight

This gives the app to other people without a cable. It needs the paid Apple Developer membership. Start with yourself, then add people you know, then share a link.

1. **Make the app at Apple, once.** In [App Store Connect](https://appstoreconnect.apple.com/apps) press +, then New App: iOS, the name from [store/LISTING.md](../store/LISTING.md), English, the app id `com.pointandlift.app`, and as SKU any text, such as `pal`. If the id is not in the list, install PAL on your phone with the cable first, or add it under [Identifiers](https://developer.apple.com/account/resources/identifiers/list).
2. **Send a build.** On the Mac, in the folder of this repository:

```bash
tool/testflight.sh
```

It builds PAL, shows what is in it, and sends nothing until you type `upload`. [Apple wants](https://developer.apple.com/news/upcoming-requirements/) Xcode 26 or later. Every run gets a higher build number by itself.

3. **Test it yourself.** Under TestFlight, make an internal group and add yourself. [Up to 100 people](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers) with access to your App Store Connect account can be in it. Install TestFlight on the phone and open the invitation. The version from the cable has the same id, so save a backup in PAL before you install over it.
4. **Then let others in.** Make an external group. It takes [up to 10,000 people](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/), and Apple reviews the first build. The texts for the form are in [store/LISTING.md](../store/LISTING.md#testflight). Testers can answer to the feedback address, so use the one for PAL.
5. **Share the link.** An external group can have a [public link](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers) with a limit on how many can join. Set it as `PAL_TESTFLIGHT_URL` on the server and the website sends iPhone testers there.

- [ ] Before step 4: `PAL_CONTACT` is filled in, and `https://your-domain/privacy` shows the same date as the privacy policy in the app.
- [ ] A build stops working [after 90 days](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/). Send a new one before that. What people recorded stays.
- [ ] Start with 5 to 10 people who really train, and ask each of them after the first workout and after two weeks. Ask where they got stuck, and look whether they came back.

GitHub does not send builds. It would need a key that can sign and upload in your name, and this repository is public.

The same build can go to the App Store later, see step 6.

### Try it on real phones

- [ ] Scan opens the camera, asks for permission first, and names a machine.
- [ ] The photo camera shows the outline, counts down and saves the photo. Try both lenses. The front one of an iPhone 17 or newer must show you upright.
- [ ] Log a whole workout with one hand, in your gym. Lock the phone during a rest and unlock it again.
- [ ] Turn on reminders for a few minutes from now on a training day and lock the phone. The reminder comes, on Android up to an hour late, and a tap opens Today. Do the same on Android after a restart of the phone. Some Android phones stop apps in the background and swallow reminders until PAL is left out of battery saving.
- [ ] Save a backup, delete the app, install it again and restore the backup.
- [ ] Turn on the largest text size and dark mode.
- [ ] Turn on flight mode. Everything but the scanner and the AI comparison must work.

## 5. Google Play

- [ ] **12 testers for 14 days.** Personal accounts created after 13 November 2023 "must run a closed test for their app with a minimum of 12 testers who have been opted in continuously for at least 14 days" ([Google](https://support.google.com/googleplay/android-developer/answer/14151465)). Ask people now, and send them to the website. It asks them to write from the Google account on their phone. Add that address to the testers of your closed test and answer with the link that the Play Console shows for joining. Ask more than 12, because some will leave.
- [ ] **After the test, delete the testers' addresses and messages.** The privacy policy promises it.
- [ ] **Health apps declaration.** Every app has to fill it in. PAL fits "Activity and Fitness" ([Google](https://support.google.com/googleplay/android-developer/answer/14738291)).
- [ ] **Data safety.** Answers that match this code:

| Question | Answer |
| --- | --- |
| Is data collected? | Yes: photos, and a random install number (Device or other IDs) |
| Why | App functionality. For the number also fraud prevention and security |
| Is it optional? | Yes for photos. The app works without scanning |
| Is it shared? | No. Your host and Anthropic process it for you, and [Google does not count service providers as sharing](https://support.google.com/googleplay/android-developer/answer/10787469) |
| Is it encrypted on the way? | Yes. The app refuses an address without https |
| Can people ask for deletion? | The server keeps nothing. Anthropic says it deletes within 30 days |

- [ ] **Content rating and target age.** The app asks people to confirm that they are 18 or older. Choose 18 and over.
- [ ] Privacy policy: `https://your-domain/privacy`. No ads. No login needed for review.
- [ ] Listing: [store/LISTING.md](../store/LISTING.md) has the texts and says which picture goes where.

The app targets Android 16 (API level 36), which [Google requires since 31 August 2026](https://support.google.com/googleplay/android-developer/answer/11926878).

- [ ] **On launch day**, set `PAL_PLAY_URL` on the server to the app's page on Google Play. The website then stops looking for testers and offers the app. `PAL_APP_STORE_URL` does the same for the App Store.

## 6. App Store

- [ ] **App privacy.** Photos or Videos, and Device ID. Purpose: App Functionality. Not linked to the person, not used for tracking. The file `ios/Runner/PrivacyInfo.xcprivacy` says the same. Photos count as collected because Anthropic can keep them for up to 30 days.
- [ ] **AI consent.** Guideline 5.1.2(i): "You must clearly disclose where personal data will be shared with third parties, including with third-party AI, and obtain explicit permission before doing so." The app asks before the first photo and names Anthropic. Keep it that way when you change texts.
- [ ] **Server on.** Reviewers test the scanner. It has to work during the review, so check the spend limit first.
- [ ] **Folding iPhone.** On an iPhone Duo, apps made with Flutter can [start blank while it is unfolded](https://github.com/flutter/flutter/issues/195401) and [freeze in the lower half of a split screen](https://github.com/flutter/flutter/issues/195954). The version PAL uses has both problems. Look whether a newer one fixes them.
- [ ] Listing and notes for the reviewer: [store/LISTING.md](../store/LISTING.md). App Store Connect shows which picture sizes it wants now.
- [ ] Age rating questions, the privacy policy at `https://your-domain/privacy` and the support address `https://your-domain/support`.

The rules are in [Apple's guidelines](https://developer.apple.com/app-store/review/guidelines/).

## 7. Get legal advice on

- [ ] The privacy text in `assets/data/privacy.json`. It was written to match what the code does. No lawyer has read it.
- [ ] Photos of bodies are sensitive, and some countries treat them as health data. Ask whether the consent in the app is enough where you launch.
- [ ] What the website has to say about you. It shows a name and an email address. Some countries, Germany among them, also want a postal address.
- [ ] Terms of use, and who is responsible when someone gets hurt. The app says that it is not medical advice. It has no terms of use yet.

Never use a customer's progress photo in a listing or an ad without written permission.

## 8. Decide before or soon after launch

- **Crash reports.** There are none, on purpose: PAL promises that nothing leaves the phone. Google Play and App Store Connect show crashes of people who agreed to share them with Google or Apple. If you want more, the privacy text and the store answers have to change first.
- **Misuse of the server.** The daily limits stop ordinary overuse. Someone determined can fake installs and use up the day's requests. Play Integrity and App Attest would stop that.
- **Exercise drawings.** 102 of the 113 exercises have them. They are RepDB's free set, made with the help of AI, and some pictures in that set are wrong. The ones in PAL were compared with its steps one by one, but not by a trainer, so ask one to look through them. The licence wants the RepDB link under You to stay. RepDB also [sells](https://repdb.co/pricing) moving versions, without that link.
- **Money.** The app is free and has no payment in it. Each scan costs you something, so decide how that gets paid before you advertise.
- **Not built:** accounts and sync between phones, videos of the movements, iPad, other languages than English.

## Sending an update

1. Raise `version` in `pubspec.yaml` and `palVersion` in `lib/core/build.dart`. A test checks that they match. The number after the `+` must go up with every upload to Google Play. `tool/testflight.sh` makes its own.
2. When you change `assets/data/privacy.json`, set its `updated` date. The app then asks for permission again before the next photo is sent.
3. Run `npm run sync` in `server/` after a change to `equipment.json` or `privacy.json`.
4. When you change the steps of an exercise, check that its drawing still fits.
5. The website quotes the app. When `test/screens/website_test.dart` fails, run `flutter test tool/build_website.dart`, which writes down where the pin goes now, and change what else it names in `server/src/home.ts`. After a change to the equipment, camera, photo or check-in screen, take their pictures again: `flutter test tool/build_screenshots.dart --name website`.
6. When Flutter has [fixed the front camera of the iPhone 17](https://github.com/flutter/flutter/issues/196204), take `dependency_overrides` out of `pubspec.yaml`.
7. Run the tests, then build as in step 4.
