import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds what is not a Dart package to the list under You, Licences.
void registerLicences() => LicenseRegistry.addLicense(() async* {
      for (final (name, file) in [
        ('MuscleMap (body drawings)', 'musclemap'),
        ('Barlow (typeface)', 'barlow'),
      ]) {
        yield LicenseEntryWithLineBreaks(
          [name],
          await rootBundle.loadString('assets/licenses/$file.txt'),
        );
      }
    });
