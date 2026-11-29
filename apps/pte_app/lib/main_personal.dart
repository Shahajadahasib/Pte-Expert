import 'package:flutter/material.dart';

import 'app/app.dart';

/// Entry point for the owner's PERSONAL release build only (decision D-17).
/// Never use this for a store/distributed build; store builds use main.dart.
///
///   flutter run --release -t lib/main_personal.dart \
///     --dart-define=PTE_BUILD_PURPOSE=personal \
///     --dart-define=PTE_API_URL=http://YOUR_MAC_IP:8000 \
///     --dart-define=PTE_DEV_TOKEN=TOKEN_FROM_mint_dev_token.py
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(PteApp(services: await AppServices.create(allowPersonal: true)));
}
