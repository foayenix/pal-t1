import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:pal_app/models/profile.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'demo.dart';
import 'fake_camera.dart';
import 'shots.dart';

void main() {
  setUpAll(loadFonts);

  inEveryLook('answers, plan and settings', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 12, api: FakeApi(), profile: look.person),
    );
    Future<Profile> saved() async =>
        (await tester.runAsync(services.settings.loadProfile))!;

    await tester.tap(find.text('You'));
    await tester.work();
    await tester.shot('you');
    expect(find.text('BMI'), findsNothing);
    await tester.go(find.text('Name'));
    await tester.shot('you_name');
    await tester.enterText(find.byType(TextField), 'Alexandra');
    await tester.go(find.text('Save'));
    await tester.go(find.text('Height'));
    await tester.go(find.text('Feet and inches'));
    await tester.shot('you_height');
    await tester.go(find.text('Save'));
    expect((await saved()).name, 'Alexandra');
    expect((await saved()).heightCm, closeTo(175.26, .001));
    await tester.go(find.text('Weight'));
    await tester.enterText(find.byType(TextField), '80');
    await tester.go(find.text('Save'));
    // 80 / 1.7526²
    await tester.go(find.text('BMI'));
    expect(find.text('BMI 26'), findsOne);
    await tester.shot('you_bmi');
    await tester.binding.handlePopRoute();
    await tester.work();
    await tester.reach(find.text('Name'));
    await tester.shot('you_filled');
    await tester.go(find.text('Height'));
    await tester.go(find.text('Remove my height'));
    expect((await saved()).heightCm, isNull);
    expect(find.text('BMI'), findsNothing);
    await tester.go(find.text('Goal'));
    await tester.shot('you_goal');
    await tester.go(find.text('Get stronger'));
    await tester.go(find.text('Save'));
    await tester.shot('you_new_plan');
    await tester.go(find.text('Show me'));
    await tester.shot('you_preview');
    await tester.go(find.text('Use this plan'));
    expect((await saved()).goal, Goal.strength);
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Smallest jumps in your gym'));
    await tester.shot('you_jumps');
    await tester.go(find.byTooltip('More, Barbell'));
    expect((await saved()).steps.values, contains(4));
    await tester.binding.handlePopRoute();
    await tester.work();
    await tester.reach(find.text('Photo reminder'));
    await tester.shot('you_2');
    await tester.reach(find.text('Licences'));
    await tester.shot('you_3');
    await tester.go(find.text('How PAL decides'));
    await tester.shot('how');
    await tester.scroll(900);
    await tester.shot('how_2');
    await tester.tap(find.byTooltip('Back').hitTestable());
    await tester.work();
    await tester.go(find.text('Privacy'));
    await tester.shot('privacy');
    await tester.go(find.text('Send equipment photos'));
    await tester.shot('privacy_agree');
    await tester.go(find.text('I agree'));
    expect((await saved()).scanConsentAt, isNotNull);
    await tester.go(find.text('Send equipment photos'));
    expect((await saved()).scanConsentAt, isNull);
  });

  inEveryLook('the credit that the drawings need', (tester, look) async {
    final browser = _FakeBrowser();
    UrlLauncherPlatform.instance = browser;
    await tester.openPal(() => demo(now: now, weeks: 3, profile: look.person));
    await tester.tap(find.text('You'));
    await tester.work();
    // RepDB's licence sets these words.
    await tester.go(find.text('Exercise data by RepDB (repdb.co)'));
    expect(browser.opened, ['https://repdb.co']);
  });

  inEveryLook('save a backup and get it back', (tester, look) async {
    final picker = _FakePicker();
    FilePickerPlatform.instance = picker;
    final services = await tester.openPal(
      () => demo(now: now, weeks: 3, photoMonths: 2, profile: look.person),
    );
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Save a backup'));
    await tester.waitFor(find.text('Backup saved.'));
    await tester.shot('backup_saved');

    expect(picker.name, 'pal-backup-2027-03-09.zip');
    final backup = picker.saved.takeBytes();
    final files = ZipDecoder().decodeBytes(backup).files.map((f) => f.name);
    expect(files, contains('pal.json'));
    // Two months, front and back, each with a small version.
    expect(files.where((name) => name.startsWith('photos/')), hasLength(8));
    expect(services.cache.listSync(), isEmpty);

    await tester.go(find.text('Restore a backup'));
    await tester.shot('restore');
    await tester.tap(find.text('Cancel'));
    await tester.work();
    await tester.go(find.text('Delete everything'));
    await tester.tap(find.text('Delete everything').last);
    await tester.waitFor(find.text('Point and Lift'));
    // On a new phone.
    picker.picked = File('${services.cache.path}/copy.zip')
      ..writeAsBytesSync(backup);
    await tester.go(find.text('Restore a backup'));
    await tester.waitFor(find.text('Start workout'));
    expect(await tester.runAsync(services.progress.photos), hasLength(4));
    expect(services.cache.listSync(), isEmpty);
  });

  inEveryLook('delete everything', (tester, look) async {
    final services = await tester.openPal(
      () => demo(now: now, weeks: 3, photoMonths: 2, profile: look.person),
    );
    await tester.tap(find.text('You'));
    await tester.work();
    await tester.go(find.text('Delete everything'));
    await tester.shot('delete');
    await tester.tap(find.text('Delete everything').last);
    await tester.waitFor(find.text('Point and Lift'));
    await tester.shot('deleted');
    expect(await tester.runAsync(services.plans.active), isNull);
    expect(await tester.runAsync(services.progress.photos), isEmpty);
    expect(await tester.runAsync(services.photos.files), isEmpty);
  });
}

/// Acts like the phone's browser.
class _FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

/// Acts like Android's windows for saving and opening a file.
class _FakePicker extends FilePickerPlatform {
  final saved = BytesBuilder();
  String? name;
  File? picked;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _PickedFile(picked!.uri);

  @override
  bool get supportsSaveFileFromStream => true;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    name = fileName;
    await data.forEach(saved.add);
    return Uri.parse('content://downloads/$fileName');
  }
}

final class _PickedFile extends PlatformFile {
  _PickedFile(this.uri);

  @override
  final Uri uri;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
