import 'package:gutgood/app/app.dart';
import 'package:gutgood/app/bootstrap.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppBootstrap.initialize();
  runApp(const GutGoodApp());
}
