import 'package:flutter/material.dart';

import 'core/lab_controller.dart';
import 'inference/litert_engine.dart';
import 'ui/lab_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = LabController(LiteRtLabEngine());
  runApp(PocketLabApp(controller: controller));
  controller.restore();
}
