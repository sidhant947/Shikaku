import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shikaku/data/services/hive_service.dart';
import 'package:shikaku/data/services/settings_service.dart';
import 'package:shikaku/ui/core/theme/app_colors.dart';
import 'package:shikaku/ui/core/theme/app_theme.dart';
import 'package:shikaku/ui/providers.dart';
import 'package:shikaku/ui/features/home/views/home_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final hiveService = HiveService();
  await hiveService.init();

  final settingsService = SettingsService();
  await settingsService.init();

  final initialSettings = settingsService.getSettings();
  AppColors.currentTheme = initialSettings.theme;

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
  ));

  runApp(
    ProviderScope(
      overrides: [
        hiveServiceProvider.overrideWithValue(hiveService),
        settingsServiceProvider.overrideWithValue(settingsService),
      ],
      child: const ShikakuApp(),
    ),
  );
}

class ShikakuApp extends ConsumerWidget {
  const ShikakuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    AppColors.currentTheme = settings.theme;
    return MaterialApp(
      title: 'Shikaku',
      theme: AppTheme.fromPreset(settings.theme),
      home: const HomeView(),
      debugShowCheckedModeBanner: false,
    );
  }
}
