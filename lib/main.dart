import 'package:dynamic_color/dynamic_color.dart';
import 'package:flow_launcher/models/app_info.dart';
import 'package:flow_launcher/screens/homescreen.dart';
import 'package:flow_launcher/screens/welcomescreen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final appDocumentDir = await getApplicationDocumentsDirectory();
  Hive.init(appDocumentDir.path);

  Hive.registerAdapter(AppInfoAdapter());

  runApp(
    DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) {
        return MaterialApp(
          title: 'Flow Launcher',
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.light,
            colorScheme: lightDynamic,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: darkDynamic,
          ),
          home: AppStartingPoint(),
        );
      },
    ),
  );
}

class AppStartingPoint extends StatelessWidget {
  const AppStartingPoint({super.key});

  // Check if the user has already seen the welcomescreen
  Future<bool> showHome() async {
    final box = await Hive.openBox('launcher_data');
    if (box.isNotEmpty) {
      final bool showHome = box.get('showHome', defaultValue: false);
      if (showHome) {
        return true;
      } else {
        return false;
      }
    } else {
      return false;
    }
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    // Set the colors of status bar and navigation bar to transparent for immersive experience
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
    );
    return Scaffold(
      body: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
        },
        child: FutureBuilder(
          future: showHome(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                height: MediaQuery.of(context).size.height,
                width: MediaQuery.of(context).size.width,
                color: Theme.of(context).canvasColor,
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      year2023: false,
                      color: Theme.of(context).primaryColor,
                    ),
                    const SizedBox(height: 14),
                    Text('Entering Flow Launcher'),
                  ],
                ),
              );
            } else if (snapshot.hasData && snapshot.data == null) {
              print('User has not yet seen welcomescreen');
              return WelcomeScreen();
            } else if (snapshot.hasData && snapshot.data == false) {
              print(
                'User has seen welcomescreen but didnt navigate to homescreen',
              );
              return WelcomeScreen();
            } else if (snapshot.hasData && snapshot.data == true) {
              print('User has seen welcomescreen and navigated to homescreen');
              return HomeScreen();
            } else {
              return WelcomeScreen();
            }
          },
        ),
      ),
    );
  }
}
