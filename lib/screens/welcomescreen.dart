// File: lib/screens/welcome_screen.dart

import 'package:flow_launcher/screens/homescreen.dart';
import 'package:flow_launcher/services/wallpaper_service.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce/hive.dart';
import 'package:permission_handler/permission_handler.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with WidgetsBindingObserver {
  final PageController pageController = PageController(initialPage: 0);
  bool _isLastPage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    pageController.addListener(() {
      setState(() {
        _isLastPage = pageController.page?.round() == 2;
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      checkPermissionAndNavigate();
    }
  }

  Future<void> checkPermissionAndNavigate() async {
    final status = await Permission.storage.status;
    if (status.isGranted) {
      navigateToHomeScreen();
      print('NavigateToHomeScreen');
    } else {
      showPermissionRationaleDialog();
      print('ShowPermissionRationaleDialog');
    }
  }

  Future<void> navigateToHomeScreen() async {
    final wallpaperBytes = await WallpaperService.getWallpaper();
    final box = await Hive.openBox('launcher_data');
    box.put('wallpaperBytes', wallpaperBytes);
    box.put('showHome', true);
    if (mounted) {
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (context) => HomeScreen()));
    }
  }

  void showPermissionRationaleDialog() {
    showAdaptiveDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          title: const Text('Permission Required'),
          content: const Text(
            'This launcher needs access to your storage to display your wallpaper.',
          ),
          actions: [
            TextButton(
              onPressed: () async {
                final status = await Permission.storage.status;
                Navigator.of(context).pop();
                if (status.isGranted) {
                  navigateToHomeScreen();
                } else {
                  final wallpaperBytes = await WallpaperService.getWallpaper();
                  final box = await Hive.openBox('launcher_data');
                  box.put('wallpaperBytes', wallpaperBytes);
                  box.put('showHome', true);
                  navigateToHomeScreen();
                }
              },
              child: const Text('Grant'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: Theme.of(context).primaryColor,
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height,
        child: Column(
          children: [
            Expanded(
              child: SizedBox(
                width: MediaQuery.of(context).size.width,
                height: MediaQuery.of(context).size.height,
                child: PageView(
                  controller: pageController,
                  children: const [
                    WelcomeScreenContent(
                      title: 'Welcome to Flow Launcher',
                      description:
                          'A beautiful and minimalist launcher for Android.',
                    ),
                    WelcomeScreenContent(
                      title: 'Customize Your Homescreen',
                      description:
                          'Drag and drop apps to create your perfect layout.',
                    ),
                    WelcomeScreenContent(
                      title: 'Ready to Begin?',
                      description:
                          'Grant the required permissions to start using the launcher.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () {
                pageController.previousPage(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOut,
                );
              },
              child: Text('Back'),
            ),
            TextButton(
              onPressed: () {
                if (_isLastPage) {
                  checkPermissionAndNavigate();
                } else {
                  pageController.nextPage(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOut,
                  );
                }
              },
              child: Text(_isLastPage ? 'Grant' : 'Next'),
            ),
          ],
        ),
      ),
    );
  }
}

class WelcomeScreenContent extends StatelessWidget {
  final String title;
  final String description;

  const WelcomeScreenContent({
    super.key,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            description,
            style: const TextStyle(fontSize: 16, color: Colors.white70),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
