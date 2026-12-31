# PAL: Point and Lift

A gym app for Android and iPhone. It plans your week, tells you what to lift next, explains the machine you point your camera at, and keeps a private photo record of your progress.

## What it does

- **Plans your week.** You say which days you train and what each day is for, such as Monday arms and shoulders, Tuesday back and arms. PAL picks the exercises, sets, reps and rests for your equipment and your time. It knows which lifts are compound and which muscles each one trains. It warns you when two days get in each other's way.
- **Adapts from your log.** After every workout it works out the next weight and reps, and says why.
- **Speaks up.** A coach on the first page says something when a lift has not moved for six weeks, when you stay away, or when your plan has more days than you do. It works by rules on the phone, without AI.
- **Reminds.** On training days the phone says what is next, at a time you pick, and again when you miss a day. Off until you turn it on. The phone does it by itself, without a server.
- **Takes your old log.** It reads the CSV files that Strong, Hevy and FitNotes export, so the first weights are your real ones.
- **Explains equipment.** Take a photo of a machine and PAL names it, shows how to use it, and says how it fits into today's workout: part of it, a swap for something, or better on another day.
- **Shows your growth.** Take photos from the same spot, with an outline to line up with. Slide between then and now, or play the whole year.
- **Checks your plan.** After four weeks you can compare photos, by yourself or with AI. After eight, and together with your log, they can suggest more sets for an area that stays behind. Photos never change your weights, because a photo cannot show how strong you are.

Everything stays on the phone. There are no accounts. A photo leaves the phone only for a scan or an AI comparison, and only after you agreed.

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer.

```bash
flutter pub get
```

```bash
flutter run
```

An iPhone takes a Mac and a few more steps. They are in [docs/LAUNCH.md](docs/LAUNCH.md#iphone), and so is [how others get the app](docs/LAUNCH.md#testflight).

Without a server address, the scanner offers a list to pick from and the photo comparison is up to you. All the rest works. To use the camera answers, start the [server](server/README.md) and pass its address:

```bash
flutter run --dart-define=PAL_API_URL=http://10.0.2.2:8787
```

`10.0.2.2` is your computer as the Android emulator sees it. For a phone on a cable, run `adb reverse tcp:8787 tcp:8787` and use `http://localhost:8787`. Every other address must start with `https`, so that photos never travel unencrypted.

| Setting | What it is |
| --- | --- |
| `PAL_API_URL` | Address of the server |
| `PAL_PUBLISHER` | Who publishes the app, shown in the privacy policy |
| `PAL_CONTACT` | Email address for questions |

For a build that goes to a store, put all three in one file. [docs/LAUNCH.md](docs/LAUNCH.md) explains that and everything else that is left to do.

## Test it

```bash
flutter analyze
```

```bash
flutter test
```

The tests in `test/screens` walk through the app in light, in dark and with large text. To see every screen, run the line below and open `test/screens/out/`. Git ignores that folder, and nothing compares the pictures.

```bash
flutter test --update-goldens test/screens
```

On a Mac with Xcode, this walks through the first day with PAL on a simulated iPhone and saves a picture of every step in `build/walk`. GitHub does it after every change to the app.

```bash
tool/walk_iphone.sh
```

And the server:

```bash
cd server && npm install && npm run check && npm test
```

## Find your way

| Folder | What is in it |
| --- | --- |
| `lib/features` | The screens, one folder per part of the app |
| `lib/services/training` | The rules: plan, progression, weekly sets, check-ins. [docs/TRAINING.md](docs/TRAINING.md) explains them |
| `lib/services/photos` | Keeps progress photos, lines them up over time and deletes the copies a phone leaves behind |
| `lib/services/vision` | Talks to the server |
| `lib/services/backup` | Saves everything in one file and reads it back |
| `lib/repositories` | The database on the phone |
| `lib/core` | Design, shared widgets, formatting |
| `assets/data` | 113 exercises, 47 pieces of equipment, the body drawing and the privacy policy |
| `assets/exercises` | Drawings of the start and the end of 102 exercises. They are not PAL's own, see below |
| `server` | The website, and the part that keeps the AI key off phones and asks Claude about photos. [server/README.md](server/README.md) explains both |
| `integration_test` | The first day with PAL, for a simulated iPhone |
| `store` | Pictures and texts for the store listing |
| `tool` | Rebuilds the body drawing, the exercise drawings, the app icons, and the pictures and answers for the stores and the website. Walks through the app on a simulated iPhone, and sends a build to TestFlight |

To change the logo, edit `MarkShape` in `lib/core/widgets/reticle.dart` and run `flutter test tool/build_icons.dart`. It redraws every icon. After a change to the screens, `flutter test tool/build_screenshots.dart` takes the pictures for the stores and the website again, and `flutter test tool/build_website.dart` writes down where the pin on the website goes. [server/README.md](server/README.md#the-website) says where the website's other pictures come from.

## Work by others

- The body drawings come from [MuscleMap](https://github.com/melihcolpan/MuscleMap) by Melih Colpan, MIT licence.
- The app's typeface is [Barlow](https://github.com/jpt/barlow) by Jeremy Tribby, the website's is [Figtree](https://github.com/erikdkennedy/figtree) by Erik Kennedy. Both have the SIL Open Font License.
- [Exercise data by RepDB (repdb.co)](https://repdb.co): the drawings that show how to do an exercise, in other colours. The licence allows them inside apps, as long as this link stays here, on the website and in the app under You. It forbids passing them on as a data set and giving them to an image model.

The licences are in `assets/licenses` and in the app under You, Licences. Figtree's is in `server/public/fonts`. PAL contains no code, pictures or texts from [openGym](https://github.com/DuarteSantos8/openGym). Its licence (AGPL-3.0) would oblige PAL to publish all its code under the same terms, its exception for app stores covers only its own author, and its exercise animations belong to another company.
