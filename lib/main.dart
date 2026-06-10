import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app/routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    // TODO: envoyer les détails à un service de monitoring si nécessaire.
    if (kReleaseMode) {
      // En release, vous pouvez forcer la fermeture de l'app si vous le souhaitez.
      // exit(1);
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'PlatformDispatcher.onError',
      context: ErrorDescription(
          'Erreur non interceptée en dehors des callbacks Flutter'),
    ));
    return true;
  };

  ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
    final String errorMessage = errorDetails.exceptionAsString();
    final String stackTrace = errorDetails.stack?.toString() ?? '';
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const Icon(Icons.error_outline, size: 64, color: Colors.red),
                const SizedBox(height: 24),
                const Text(
                  'Une erreur est survenue lors de l’affichage.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Text(
                  errorMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black87),
                ),
                if (kDebugMode) ...[
                  const SizedBox(height: 16),
                  const Text('Stack trace :',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  Text(stackTrace,
                      style: const TextStyle(fontSize: 12),
                      textAlign: TextAlign.left),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  };

  runZonedGuarded(() {
    runApp(const MyApp());
  }, (error, stack) {
    FlutterError.reportError(FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'runZonedGuarded',
      context: ErrorDescription('Erreur asynchrone non interceptée'),
    ));
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      routes: AppRoutes.routes,
      initialRoute: AppRoutes.qrTokenValidation,
    );
  }
}
