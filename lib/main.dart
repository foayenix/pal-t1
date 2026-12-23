import 'package:material_ui/material_ui.dart';

import 'app/pal_root.dart';
import 'services/pal_services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PalRoot(open: PalServices.open));
}
