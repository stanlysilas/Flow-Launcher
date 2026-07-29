import 'dart:async';
import 'dart:ui';

import 'package:flow_launcher/screens/app_drawer.dart';
import 'package:flow_launcher/screens/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:flow_launcher/services/wallpaper_service.dart';
import 'package:hive_ce/hive.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late Future<Map<String, dynamic>> _dataFuture;
  final _appDrawerController = DraggableScrollableController();
  late List<List<AppInfo?>> homeScreenLayout;
  final int gridSize = 20;
  final int dockSize = 4;
  double drawerOpacity = 0.0;
  late bool isDockOpen;
  late List<AppInfo?> dockLayout;
  AppInfo searchBarApp = AppInfo();
  late bool isEditing;
  Timer? longPressTimer;
  Timer? appDragTimer;
  PageController pageController = PageController(initialPage: 0);
  final TextEditingController searchController = TextEditingController();
  late Uint8List wallpaperBytes;
  final searchFocusNode = FocusNode();
  bool? showKeyboard;

  @override
  void initState() {
    super.initState();
    getWallpaper();
    isEditing = false;
    isDockOpen = false;
    _dataFuture = loadAllData();
    // WidgetsBinding.instance.addObserver(this);
    // SystemChrome.setSystemUIOverlayStyle(
    //   const SystemUiOverlayStyle(
    //     statusBarColor: Colors.transparent,
    //     systemNavigationBarColor: Colors.transparent,
    //   ),
    // );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_appDrawerController.isAttached) {
        _appDrawerController.addListener(() {
          setState(() {
            // Calculate opacity based on the drawer's size.
            // Opacity is 0 when closed and 0.5 when fully open.
            drawerOpacity = _appDrawerController.size * 0.5;
          });
        });
      }
    });
  }

  void toggleEditMode() {
    setState(() {
      isEditing = !isEditing;
    });
  }

  void getWallpaper() async {
    final box = await Hive.openBox('launcher_data');
    wallpaperBytes = box.get('wallpaperBytes');
  }

  @override
  void dispose() {
    // This is crucial to prevent memory leaks.
    longPressTimer?.cancel();
    appDragTimer?.cancel();
    _appDrawerController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // This method is called whenever the app's lifecycle state changes.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      print('App is opened again and is in foreground');
      // The app has just returned to the foreground.
      // We check if the drawer is open and close it if it is.
      if (_appDrawerController.isAttached && _appDrawerController.size > 0.0) {
        _appDrawerController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeIn,
        );
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      print('App is sent to recents or home button is clicked');
    }
  }

  // The corrected _loadAllData method
  Future<Map<String, dynamic>> loadAllData() async {
    final box = await Hive.openBox('launcher_data');

    // 1. Declare as nullable: The result of box.get() can be null.
    final dynamic savedLayout = box.get('home_screen_layout');
    final dynamic savedDockLayout = box.get('dock_layout');

    // Load the searchbarIcon also
    getSearchBarApp();

    List<List<AppInfo?>> homeScreenLayout;

    // 2. Check for null and only proceed if data exists.
    if (savedLayout != null && (savedLayout as List).isNotEmpty) {
      homeScreenLayout = (savedLayout)
          .map(
            (page) => (page as List)
                .map(
                  (app) => app != null
                      // 3. Ensure deep casting for nested maps
                      ? AppInfo.fromMap(app.cast<String, dynamic>())
                      : null,
                )
                .toList(),
          )
          .toList();
    } else {
      homeScreenLayout = [List.generate(gridSize, (index) => null)];
    }

    // --- Dock Layout ---
    List<AppInfo?> dockLayout;
    if (savedDockLayout != null && (savedDockLayout as List).isNotEmpty) {
      dockLayout = (savedDockLayout)
          .map(
            (app) => app != null
                ? AppInfo.fromMap(app.cast<String, dynamic>())
                : null,
          )
          .toList();
    } else {
      dockLayout = List.generate(dockSize, (index) => null);

      final playStore = await FlutterDeviceApps.getApp(
        'com.android.vending',
        includeIcon: true,
      );
      final calendarApp = await FlutterDeviceApps.getApp(
        'com.google.android.calendar',
        includeIcon: true,
      );

      if (playStore != null) dockLayout[0] = playStore;
      if (calendarApp != null) dockLayout[1] = calendarApp;

      await box.put(
        'dock_layout',
        dockLayout.map((app) => app?.toMap()).toList(),
      );
    }

    // 4. Update the state variables after loading everything.
    setState(() {
      this.homeScreenLayout = homeScreenLayout;
      this.dockLayout = dockLayout;
    });

    List<dynamic> results = await Future.wait([
      _getLaunchableApps(),
      _getInitialApps(),
    ]);

    return {'apps': results[0], 'initialApps': results[1]};
  }

  Future<void> saveLayout() async {
    final box = Hive.box('launcher_data');
    final homeLayoutToSave = homeScreenLayout
        .map((page) => page.map((app) => app?.toMap()).toList())
        .toList();
    final dockLayoutToSave = dockLayout.map((app) => app?.toMap()).toList();
    await box.put('home_screen_layout', homeLayoutToSave);
    await box.put('dock_layout', dockLayoutToSave);
  }

  Future<List<AppInfo>> _getLaunchableApps() async {
    final box = Hive.box('launcher_data');
    final appsSavedToLocal = box.get('appsSavedToLocal') ?? false;
    if (appsSavedToLocal) {
      // 1. If flag is true, load directly from Hive cache (Faster)
      final List<dynamic>? appsListDynamic = box.get('all_apps_list');
      if (appsListDynamic != null) {
        final List<AppInfo> cachedApps = appsListDynamic
            .map((app) => AppInfo.fromMap(app.cast<String, dynamic>()))
            .toList();

        // Note: Caching only saves on startup. It won't detect new installs/uninstalls
        // until a full system fetch is done. We are accepting this compromise for speed.
        return cachedApps;
      }
    }

    // 2. If no cache or first run, fetch everything from the system (Slow but accurate)
    final List<AppInfo> apps = await FlutterDeviceApps.listApps(
      includeSystem: true,
      onlyLaunchable: true,
      includeIcons: true,
    );
    apps.sort((a, b) => a.appName!.compareTo(b.appName!));

    // 3. Save the fetched list to Hive for next time
    await box.put('all_apps_list', apps.map((app) => app.toMap()).toList());
    await box.put('appsSavedToLocal', true);

    return apps;
  }

  Future<List<AppInfo>> _getInitialApps() async {
    final List<AppInfo> initialApps = [];
    final flowLauncher = await FlutterDeviceApps.getApp(
      'com.example.flow_launcher',
      includeIcon: true,
    );
    initialApps.add(flowLauncher as AppInfo);

    // Add other initial apps here
    final playStore = await FlutterDeviceApps.getApp(
      'com.android.vending',
      includeIcon: true,
    );
    if (playStore != null) initialApps.add(playStore);

    return initialApps;
  }

  // You can add a method to update the layout
  void onAppDropped(int pageIndex, int cellIndex, AppInfo droppedApp) {
    setState(() {
      final existingApp = homeScreenLayout[pageIndex][cellIndex];
      if (existingApp != null) {
        // Swap logic: Find the first empty spot and move the existing app there.
        final emptyIndex = homeScreenLayout[pageIndex].indexOf(null);
        if (emptyIndex != -1) {
          homeScreenLayout[pageIndex][emptyIndex] = existingApp;
        } else {
          // No empty spot, so just replace. This is a simplified fallback.
        }
      }
      homeScreenLayout[pageIndex][cellIndex] = droppedApp;
    });
    saveLayout();
  }

  void onDockAppDropped(int cellIndex, AppInfo droppedApp) {
    setState(() {
      final existingApp = dockLayout[cellIndex];
      if (existingApp != null) {
        // Find the first empty spot on the home screen and move it there.
        // Simplified for this example.
        final emptyIndex = homeScreenLayout[0].indexOf(null);
        if (emptyIndex != -1) {
          homeScreenLayout[0][emptyIndex] = existingApp;
        }
      }
      dockLayout[cellIndex] = droppedApp;
    });
    saveLayout();
  }

  // You can add this method to your _HomeScreenState class
  void showPopup(BuildContext context, Offset tapPosition) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;
    Column(children: []);
    showMenu(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadiusGeometry.circular(24),
      ),
      elevation: 0,
      menuPadding: EdgeInsets.all(0),
      position: RelativeRect.fromRect(
        tapPosition & const Size(220, 40), // Where the menu will be displayed
        Offset.zero & overlay.size, // The size of the overlay
      ),
      popUpAnimationStyle: AnimationStyle(
        curve: Curves.bounceOut,
        duration: Duration(milliseconds: 500),
        reverseCurve: Curves.bounceInOut,
        reverseDuration: Duration(milliseconds: 500),
      ),
      items: [
        PopupMenuItem(
          onTap: () {
            // Call Set Wallpaper native method
            WallpaperService.setWallpaper();
          },
          value: 'wallpaper',
          child: Padding(
            padding: const EdgeInsets.only(bottom: 1.0),
            child: ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 8),
              leading: Icon(Icons.palette_outlined),
              title: Text('Wallpaper & style'),
              textColor: Theme.of(context).textTheme.labelMedium!.color,
              tileColor: Theme.of(context).primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadiusGeometry.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                  bottomLeft: Radius.circular(2),
                  bottomRight: Radius.circular(2),
                ),
              ),
            ),
          ),
        ),
        PopupMenuItem(
          onTap: () {
            // Display the Widgets Page for now
            // TODO: IMPLEMENT THE ADDING OF WIDGETS TO THE HOMESCREEN LATER
            const MethodChannel platform = MethodChannel(
              'com.example.flow_launcher/launcher',
            );
            try {
              platform.invokeMethod('addWidgets');
            } on PlatformException catch (e) {
              print("Failed to add widgets: '${e.message}'.");
            }
          },
          value: 'widgets',
          child: Padding(
            padding: const EdgeInsets.only(top: 1.0, bottom: 1),
            child: ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 8),
              leading: Icon(Icons.widgets_outlined),
              title: Text('Widgets'),
              textColor: Theme.of(context).textTheme.labelMedium!.color,
              tileColor: Theme.of(context).primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadiusGeometry.circular(2),
              ),
            ),
          ),
        ),
        PopupMenuItem(
          onTap: () {
            // Navigate to the Flow Launcher settings page
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (context) => Settings()));
          },
          value: 'settings',
          child: Padding(
            padding: const EdgeInsets.only(top: 1.0),
            child: ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 8),
              leading: Icon(Icons.settings_outlined),
              title: Text('Home settings'),
              textColor: Theme.of(context).textTheme.labelMedium!.color,
              tileColor: Theme.of(context).primaryColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadiusGeometry.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Get search bar icon
  Future<AppInfo> getSearchBarApp() async {
    searchBarApp =
        await FlutterDeviceApps.getApp(
              'com.google.android.googlequicksearchbox',
              includeIcon: true,
            )
            as AppInfo;
    return searchBarApp;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _dataFuture,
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
                Text('Loading your awesome homescreen'),
              ],
            ),
          );
        } else if (snapshot.hasError) {
          return Center(child: Text('Error of the app: ${snapshot.error}'));
        } else if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          List<AppInfo> appInfo = snapshot.data!['apps'];
          // List<AppInfo> initialApps = snapshot.data!['initialApps'];
          final double dockHeight = 70.0 + 16.0 * 8; // 70 height + 2x16 margin
          final double safeAreaHeight = MediaQuery.of(context).padding.bottom;
          final double gridHeight =
              MediaQuery.of(context).size.height - dockHeight - safeAreaHeight;

          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              // Check if the drawer is open.
              if (_appDrawerController.isAttached &&
                  _appDrawerController.size > 0.0) {
                _appDrawerController.animateTo(
                  0.0,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeIn,
                );
              }
            },
            child: Scaffold(
              backgroundColor: Colors.transparent,
              // This is the key fix to display the wallpaper behind the status bar.
              extendBodyBehindAppBar: true,
              extendBody: true,
              // The body is now a simple stack with the wallpaper as the base layer.
              body: Builder(
                builder: (scaffoldContext) {
                  return NotificationListener<DraggableScrollableNotification>(
                    onNotification: (notification) {
                      setState(() {
                        drawerOpacity = notification.extent;
                      });
                      return false;
                    },
                    // UNIVERSAL GESTURE DETECTOR
                    child: GestureDetector(
                      onTap: () {
                        if (isEditing) {
                          setState(
                            () {
                              isEditing = false;
                            },
                          ); // Return to normal mode if its toggled as isEditing
                        }
                      },
                      // The long press on an empty area toggles edit mode
                      // onLongPress: () {
                      //   longPressTimer = Timer(Duration(milliseconds: 300), () {
                      //     setState(() {
                      //       isEditing = true;
                      //     });
                      //   });
                      // },
                      onLongPressStart: (details) {
                        // We get the local position from the details object
                        final tapPositionX = details.localPosition.dx;
                        final tapPositionY = details.localPosition.dy;
                        showPopup(
                          scaffoldContext,
                          Offset(tapPositionX, tapPositionY),
                        );
                      },
                      // onLongPressEnd: (details) {
                      //   longPressTimer?.cancel();
                      // },
                      // onVerticalDragUpdate: (details) {
                      //   if (isEditing) {
                      //     setState(() {
                      //       isEditing = false;
                      //     }); // Return to normal mode if its toggled as isEditing
                      //   }
                      //   // Check for a swipe-up gesture
                      //   if (details.primaryDelta! < 0) {
                      //     // Animate the app drawer to a specific position
                      //     _appDrawerController.animateTo(
                      //       1,
                      //       duration: const Duration(milliseconds: 300),
                      //       curve: Curves.easeOut,
                      //     );
                      //   } else if (details.primaryDelta! > 0) {
                      //     _appDrawerController.animateTo(
                      //       0,
                      //       duration: const Duration(milliseconds: 300),
                      //       curve: Curves.easeIn,
                      //     );
                      //   }
                      // },
                      onVerticalDragEnd: (details) {
                        // Check the velocity of the drag
                        if (details.velocity.pixelsPerSecond.dy < -200) {
                          // This is a fast swipe up (a fling)
                          _appDrawerController.animateTo(
                            1, // Open to 80%
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                          // setState(() {
                          //   isDockOpen = true;
                          // });
                        } else if (details.velocity.pixelsPerSecond.dy > 200) {
                          // This is a fast swipe down (a fling)
                          _appDrawerController.animateTo(
                            0.0, // Close to 0%
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                          );
                          // setState(() {
                          //   isDockOpen = false;
                          // });
                        } else {
                          // This is a slow drag, so we check the current position
                          if (_appDrawerController.size > 0.4) {
                            // If it's more than 40% open, snap it to fully open
                            _appDrawerController.animateTo(
                              1,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                            );
                            // setState(() {
                            //   isDockOpen = true;
                            // });
                          } else {
                            // Otherwise, snap it to fully closed
                            _appDrawerController.animateTo(
                              0.0,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                            );
                            // setState(() {
                            //   isDockOpen = false;
                            // });
                          }
                        }
                      },
                      child: Stack(
                        children: [
                          // Wallpaper of the device
                          // 1. THIS IS THE MAIN BACKGROUND
                          if (wallpaperBytes.isNotEmpty)
                            Container(
                              decoration: BoxDecoration(
                                image: DecorationImage(
                                  image: MemoryImage(wallpaperBytes),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            )
                          else
                            Container(color: Colors.black),

                          // Display a Blur effect and dimming effect when editing is toggled
                          Positioned.fill(
                            child: AnimatedOpacity(
                              opacity: drawerOpacity,
                              duration: const Duration(milliseconds: 100),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: 15,
                                  sigmaY: 15,
                                ),
                                child: Container(color: Colors.black38),
                              ),
                            ),
                          ),

                          // DragTarget gridview for the apps to be placed on homescreen
                          // 2. THIS IS THE APPGRID LAYER
                          SafeArea(
                            bottom: false,
                            child: AnimatedScale(
                              scale: drawerOpacity == 0.0 ? 1.0 : 0.95,
                              duration: const Duration(milliseconds: 300),
                              child: AnimatedScale(
                                scale: isEditing ? 0.75 : 1.0,
                                duration: const Duration(milliseconds: 300),
                                child: SizedBox(
                                  height: gridHeight,
                                  child: PageView.builder(
                                    controller: pageController,
                                    onPageChanged: (value) {},
                                    itemCount: homeScreenLayout.length,
                                    itemBuilder: (context, pageIndex) {
                                      return Container(
                                        height: gridHeight,
                                        padding: const EdgeInsets.only(
                                          left: 12.0,
                                          right: 12,
                                          bottom: 0,
                                          top: 20,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: isEditing
                                              ? BorderRadius.circular(24)
                                              : null,
                                          border: isEditing
                                              ? Border.all(
                                                  width: 2.5,
                                                  color: Theme.of(context)
                                                      .buttonTheme
                                                      .colorScheme!
                                                      .onPrimaryContainer,
                                                )
                                              : null,
                                        ),
                                        child: Column(
                                          children: [
                                            // Top Widget area
                                            // TODO: CHANGE TO ACTUAL AT A GLANCE WIDGET LATER
                                            // Empty container as of now, pre-alpha build
                                            Container(
                                              height: 102,
                                              width: MediaQuery.of(
                                                context,
                                              ).size.width,
                                              padding: EdgeInsets.only(
                                                left: 20,
                                              ),
                                              alignment: Alignment.centerLeft,
                                              // decoration: BoxDecoration(
                                              //   border: Border.all(
                                              //     color: Theme.of(context)
                                              //         .buttonTheme
                                              //         .colorScheme!
                                              //         .onPrimaryContainer,
                                              //   ),
                                              // ),
                                              child: Text(
                                                DateFormat(
                                                  'EEE, LLL yy',
                                                ).format(DateTime.now()),
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w500,
                                                  color: Theme.of(context)
                                                      .primaryTextTheme
                                                      .bodyMedium!
                                                      .color,
                                                  shadows: [
                                                    Shadow(
                                                      offset: Offset(0, 0),
                                                      blurRadius: 10,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            // Distance between the At a Glance and the AppGrid
                                            const SizedBox(height: 18),
                                            // Main app grid of the homescreen
                                            Expanded(
                                              child: GridView.builder(
                                                gridDelegate:
                                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                                      crossAxisCount: 4,
                                                      childAspectRatio: 0.95,
                                                      mainAxisSpacing: 6,
                                                    ),
                                                itemCount: gridSize,
                                                // scrollDirection: Axis.horizontal,
                                                physics:
                                                    NeverScrollableScrollPhysics(),
                                                shrinkWrap: true,
                                                itemBuilder: (context, cellIndex) {
                                                  final app =
                                                      homeScreenLayout[pageIndex][cellIndex];
                                                  return DragTarget<AppInfo>(
                                                    onWillAcceptWithDetails:
                                                        (data) => true,
                                                    onAcceptWithDetails:
                                                        (
                                                          DragTargetDetails
                                                          details,
                                                        ) {
                                                          final droppedApp =
                                                              details.data;
                                                          onAppDropped(
                                                            pageIndex,
                                                            cellIndex,
                                                            droppedApp,
                                                          );
                                                        },
                                                    builder:
                                                        (
                                                          context,
                                                          candidateData,
                                                          rejectedData,
                                                        ) {
                                                          return Container(
                                                            decoration: BoxDecoration(
                                                              // Highlight the drop zone if an app is hovering over it
                                                              border: Border.all(
                                                                width: 3,
                                                                color:
                                                                    candidateData
                                                                        .isNotEmpty
                                                                    ? Theme.of(
                                                                            context,
                                                                          )
                                                                          .buttonTheme
                                                                          .colorScheme!
                                                                          .onPrimaryContainer
                                                                    : Colors
                                                                          .transparent,
                                                              ),

                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    16,
                                                                  ),
                                                            ),
                                                            child: app != null
                                                                ? LongPressDraggable<
                                                                    AppInfo
                                                                  >(
                                                                    data: app,
                                                                    delay: Duration(
                                                                      milliseconds:
                                                                          300,
                                                                    ),
                                                                    feedback: Image.memory(
                                                                      app.iconBytes!,
                                                                      height:
                                                                          60,
                                                                      width: 60,
                                                                    ),
                                                                    onDraggableCanceled:
                                                                        (
                                                                          velocity,
                                                                          offset,
                                                                        ) {
                                                                          toggleEditMode();
                                                                        },
                                                                    onDragStarted: () {
                                                                      homeScreenLayout[pageIndex][cellIndex] =
                                                                          null;
                                                                      toggleEditMode();
                                                                    },
                                                                    onDragCompleted:
                                                                        () {
                                                                          toggleEditMode();
                                                                        },
                                                                    child: GestureDetector(
                                                                      onTap: () {
                                                                        if (isEditing) {
                                                                          toggleEditMode();
                                                                        } else {
                                                                          if (app.packageName ==
                                                                              'com.example.flow_launcher') {
                                                                            // Navigate to the Flow Launcher settings page
                                                                            Navigator.of(
                                                                              context,
                                                                            ).push(
                                                                              MaterialPageRoute(
                                                                                builder:
                                                                                    (
                                                                                      context,
                                                                                    ) => Settings(),
                                                                              ),
                                                                            );
                                                                          }
                                                                          FlutterDeviceApps.openApp(
                                                                            app.packageName!,
                                                                          );
                                                                        }
                                                                      },
                                                                      onLongPress: () {
                                                                        // TODO: CREATE A POP UP MENU WITH THE OPTIONS FROM THE APP AND OTHERS LIKE APP INFO ETC
                                                                        // Navigate to the Flow Launcher settings if long pressed on it
                                                                        if (app.packageName ==
                                                                            'com.example.flow_launcher') {
                                                                          // Navigate to the Flow Launcher settings page
                                                                          Navigator.of(
                                                                            context,
                                                                          ).push(
                                                                            MaterialPageRoute(
                                                                              builder:
                                                                                  (
                                                                                    context,
                                                                                  ) => Settings(),
                                                                            ),
                                                                          );
                                                                        }
                                                                      },
                                                                      child: Column(
                                                                        children: [
                                                                          if (app.iconBytes !=
                                                                              null)
                                                                            Image.memory(
                                                                              app.iconBytes!,
                                                                              height: 60,
                                                                              width: 60,
                                                                            )
                                                                          else
                                                                            const Icon(
                                                                              Icons.apps,
                                                                              size: 40,
                                                                            ),
                                                                          const SizedBox(
                                                                            height:
                                                                                4,
                                                                          ),
                                                                          Text(
                                                                            app.appName!,
                                                                            maxLines:
                                                                                1,
                                                                            style: const TextStyle(
                                                                              color: Colors.white,
                                                                            ),
                                                                            textAlign:
                                                                                TextAlign.center,
                                                                            overflow:
                                                                                TextOverflow.clip,
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                  )
                                                                : null,
                                                          );
                                                        },
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: SafeArea(
                              child: Stack(
                                alignment: Alignment.topCenter,
                                children: [
                                  // TODO: IMPLEMENT THE PAGE COUNTER DOTS (PLACEHOLDER AS OF NOW)
                                  // TODO: IT'S NOT WORKING, NOT DISPLAYING, DEBUG LATER WHEN IMPLEMENTING
                                  // Container(
                                  //   height: 15,
                                  //   width: 32,
                                  //   decoration: BoxDecoration(
                                  //     borderRadius: BorderRadius.circular(100),
                                  //     color: Colors.red,
                                  //   ),
                                  // ),
                                  // The dock of the HomeScreen
                                  // 3. DOCK OF THE HOMESCREEN BELOW THE APPGRID
                                  Container(
                                    // height: 100,
                                    padding: const EdgeInsets.only(
                                      left: 12,
                                      right: 12,
                                      bottom: 8,
                                      top: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      // color: Colors.white.withAlpha(80),
                                      borderRadius: BorderRadius.only(
                                        topLeft: Radius.circular(24),
                                        topRight: Radius.circular(24),
                                      ),
                                    ),
                                    child: Wrap(
                                      runSpacing: 4,
                                      children: [
                                        // GridView Row section for the dock applications
                                        GridView.builder(
                                          padding: EdgeInsets.only(
                                            left: 20,
                                            right: 20,
                                          ),
                                          physics:
                                              NeverScrollableScrollPhysics(),
                                          shrinkWrap: true,
                                          gridDelegate:
                                              SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: 4,
                                                childAspectRatio: 0.95,
                                                crossAxisSpacing: 36,
                                              ),
                                          itemCount: 4,
                                          itemBuilder: (context, index) {
                                            final app = dockLayout[index];
                                            return DragTarget<AppInfo>(
                                              onWillAcceptWithDetails: (data) =>
                                                  true,
                                              onAcceptWithDetails:
                                                  (DragTargetDetails details) {
                                                    final droppedApp =
                                                        details.data;
                                                    onDockAppDropped(
                                                      index,
                                                      droppedApp,
                                                    );
                                                  },
                                              builder:
                                                  (
                                                    context,
                                                    candidateData,
                                                    rejectedData,
                                                  ) {
                                                    return Container(
                                                      decoration: BoxDecoration(
                                                        border: Border.all(
                                                          width: 3,
                                                          // TODO: CHANGE THE COLOR HERE TO THE THEME COLOR
                                                          color:
                                                              candidateData
                                                                  .isNotEmpty
                                                              ? Colors.white
                                                                    .withAlpha(
                                                                      80,
                                                                    )
                                                              : Colors
                                                                    .transparent,
                                                        ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              16,
                                                            ),
                                                      ),
                                                      child: app != null
                                                          ? LongPressDraggable<
                                                              AppInfo
                                                            >(
                                                              data: app,
                                                              delay: Duration(
                                                                milliseconds:
                                                                    300,
                                                              ),
                                                              feedback:
                                                                  Image.memory(
                                                                    app.iconBytes!,
                                                                    height: 60,
                                                                    width: 60,
                                                                  ),
                                                              child: GestureDetector(
                                                                onTap: () {
                                                                  // If its Flow Launcher then open its settings page
                                                                  if (app.packageName ==
                                                                      'com.example.flow_launcher') {
                                                                    // Navigate to the Flow Launcher settings page
                                                                    Navigator.of(
                                                                      context,
                                                                    ).push(
                                                                      MaterialPageRoute(
                                                                        builder:
                                                                            (
                                                                              context,
                                                                            ) =>
                                                                                Settings(),
                                                                      ),
                                                                    );
                                                                  }
                                                                },
                                                                onLongPress: () {
                                                                  // TODO: IMPLEMENT THE POPUP MENU WITH APP SPECIFIC OPTIONS AND OTHERS
                                                                  // Open Flow launcher settings if its long pressed
                                                                  if (app.packageName ==
                                                                      'com.example.flow_launcher') {
                                                                    // Navigate to the Flow Launcher settings page
                                                                    Navigator.of(
                                                                      context,
                                                                    ).push(
                                                                      MaterialPageRoute(
                                                                        builder:
                                                                            (
                                                                              context,
                                                                            ) =>
                                                                                Settings(),
                                                                      ),
                                                                    );
                                                                  }
                                                                },
                                                                child: Image.memory(
                                                                  app.iconBytes!,
                                                                ),
                                                              ),
                                                              onDragStarted: () {
                                                                setState(() {
                                                                  dockLayout[index] =
                                                                      null;
                                                                });
                                                              },
                                                            )
                                                          : null,
                                                    );
                                                  },
                                            );
                                          },
                                        ),
                                        // Search widget in the dock
                                        // TODO: SUPPORT ON DEVICE SEARCH (FILES, CONTACTS ETC), DEFAULT BROWSER SEARCH, CUSTOM SEARCH ENGINE
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 24.0,
                                          ),
                                          child: SearchBar(
                                            controller: searchController,
                                            focusNode: searchFocusNode,
                                            leading: IconButton(
                                              padding: EdgeInsets.all(0),
                                              icon: Image.asset(
                                                'lib/assets/google2025Logo.png',
                                                scale: 10,
                                              ),
                                              onPressed: () {
                                                // Navigate to the Google App when tapped on the Google logo (If it's Google Search)
                                                FlutterDeviceApps.openApp(
                                                  searchBarApp.packageName!,
                                                );
                                              },
                                              onLongPress: () {},
                                            ),
                                            trailing: [
                                              // TODO: CHANGE THIS ICON TO SOMETHING USEFUL LATER LIKE VOICE SEARCH OR REMOVE IT COMPLETELY
                                              IconButton(
                                                onPressed: () {},
                                                icon: Icon(Icons.mic, size: 30),
                                              ),
                                              IconButton(
                                                onPressed: () {},
                                                icon: Icon(
                                                  Icons.g_translate,
                                                  size: 30,
                                                ),
                                              ),
                                            ],
                                            onTap: () {
                                              _appDrawerController
                                                  .animateTo(
                                                    1,
                                                    duration: Duration(
                                                      milliseconds: 300,
                                                    ),
                                                    curve: Curves.easeOut,
                                                  )
                                                  .then((value) {
                                                    setState(() {
                                                      searchFocusNode.unfocus();
                                                      showKeyboard = true;
                                                    });
                                                  });
                                            },
                                            onTapOutside: (event) {
                                              searchController.clear();
                                              searchFocusNode.unfocus();
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Display a Blur effect and dimming effect when drawer is opened
                          // Positioned.fill(
                          //   child: AnimatedOpacity(
                          //     opacity: drawerOpacity,
                          //     duration: const Duration(milliseconds: 100),
                          //     child: BackdropFilter(
                          //       filter: ImageFilter.blur(
                          //         sigmaX: 15,
                          //         sigmaY: 15,
                          //       ),
                          //       child: Container(color: Colors.black12),
                          //     ),
                          //   ),
                          // ),
                          // 4. The Actual draggable app drawer sheet hidden initially
                          DraggableScrollableSheet(
                            controller: _appDrawerController,
                            initialChildSize: 0.0,
                            minChildSize: 0.0,
                            maxChildSize: 1,
                            shouldCloseOnMinExtent: false,
                            snap: true,
                            snapAnimationDuration: Duration(milliseconds: 300),
                            // This builder function creates the content of the drawer.
                            builder: (context, scrollController) {
                              return AppDrawer(
                                appInfo: appInfo,
                                scrollController: scrollController,
                                searchController: searchController,
                                showKeyboard: showKeyboard,
                              );
                            },
                          ),

                          // The rest of the content (like the app grid) goes here.
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        } else {
          return const Center(child: Text('No apps to show'));
        }
      },
    );
  }
}
