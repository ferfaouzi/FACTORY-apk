import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/app_state.dart';
import 'core/i18n.dart';
import 'ui/router.dart';
import 'ui/theme.dart';

class ViralFactoryApp extends ConsumerStatefulWidget {
  const ViralFactoryApp({super.key});

  @override
  ConsumerState<ViralFactoryApp> createState() => _ViralFactoryAppState();
}

class _ViralFactoryAppState extends ConsumerState<ViralFactoryApp> {
  final _router = buildRouter();

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme =
        AppTheme.values.asNameMap()[settings.value?['theme']] ??
        AppTheme.violetAi;
    if (settings.hasError) {
      return MaterialApp(
        theme: theme.data,
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SelectableText('SQLite : ${settings.error}'),
            ),
          ),
        ),
      );
    }
    // L'écran de démarrage reste affiché tant que la base s'ouvre.
    if (!settings.hasValue) {
      return MaterialApp(
        theme: theme.data,
        debugShowCheckedModeBanner: false,
        home: const SplashScreen(),
      );
    }
    return MaterialApp.router(
      title: 'Viral Factory AI 2027',
      debugShowCheckedModeBanner: false,
      theme: theme.data,
      locale: switch (settings.value!['language']) {
        final String code => AppLanguage.byCode(code),
        null => AppLanguage.forDevice(
          WidgetsBinding.instance.platformDispatcher.locale,
        ),
      }.locale,
      supportedLocales: [for (final l in AppLanguage.values) l.locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _router,
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.movie_filter,
            size: 88,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'VIRAL FACTORY AI',
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          const CircularProgressIndicator(),
        ],
      ),
    ),
  );
}
