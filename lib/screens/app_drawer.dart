// File: lib/screens/app_drawer.dart

import 'package:flow_launcher/screens/settings/settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_device_apps/flutter_device_apps.dart';

// This widget is now StatelessWidget because it just receives data and renders it.
class AppDrawer extends StatefulWidget {
  final List<AppInfo> appInfo;
  final ScrollController scrollController;
  final TextEditingController? searchController;
  final bool? showKeyboard;

  const AppDrawer({
    super.key,
    required this.appInfo,
    required this.scrollController,
    this.searchController,
    this.showKeyboard,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  late List<AppInfo> fullAppList;
  final SearchController searchController = SearchController();
  AppInfo searchBarApp = AppInfo();
  final searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    loadApps(null);
    if (widget.showKeyboard == true) {
      searchFocusNode.nextFocus();
    }
  }

  // Does not work currently
  // TODO: IMPLEMENT FUNCTIONALITY TO RESET SEARCH AND DISPLAY ALL APPS WHEN TAPPED ON BACK BUTTON OR HOMEBUTTON
  // @override
  // void didChangeAppLifecycleState(AppLifecycleState state) {
  //   if (state == AppLifecycleState.resumed) {
  //     // The app has just returned to the foreground.
  //     if (searchController.text.isNotEmpty) {
  //       searchController.text == '';
  //     }
  //   }
  // }

  void loadApps(String? incomingQuery) {
    final String query = (incomingQuery ?? '').toLowerCase();

    if (query.isEmpty) {
      setState(() {
        fullAppList = widget.appInfo;
      });
    } else {
      setState(() {
        fullAppList = widget.appInfo
            .where((app) => app.appName!.toLowerCase().contains(query))
            .toList();
      });
    }
    getSearchBarApp();
  }

  // A method to unfocus the keyboard
  void unfocusKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
  }

  // Native Call Helper to launch the browser
  Future<void> launchDefaultSearch(String query) async {
    const MethodChannel platform = MethodChannel(
      'com.example.flow_launcher/launcher',
    );
    try {
      await platform.invokeMethod('launchDefaultSearch', {'query': query});
    } on PlatformException catch (e) {
      print("Failed to launch default search: '${e.message}'.");
    }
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
    final String currentQuery = searchController.text;
    // The AppDrawer's build method just renders the GridView.
    return GestureDetector(
      onTap: unfocusKeyboard,
      // onLongPress: () {
      //   print('Long pressed in AppDrawer. Do something or ignore');
      // },
      behavior: HitTestBehavior.opaque,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: MediaQuery.of(context).size.height,
          width: MediaQuery.of(context).size.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
            color: Theme.of(context).canvasColor.withAlpha(220),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 24,
            children: [
              // Handle icon for the drawer
              Container(
                height: 5,
                width: 32,
                margin: EdgeInsets.only(top: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryFixedDim,
                  borderRadius: BorderRadius.circular(100),
                ),
              ),
              // Search Bar with Hero animation from the HomeScreen
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32.0),
                child: SearchBar(
                  controller: searchController,
                  focusNode: searchFocusNode,
                  hintText: 'Search your apps and more',
                  hintStyle: WidgetStatePropertyAll(TextStyle(fontSize: 20)),
                  textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 20)),
                  elevation: WidgetStatePropertyAll(0),
                  padding: const WidgetStatePropertyAll<EdgeInsets>(
                    EdgeInsets.symmetric(horizontal: 8.0),
                  ),
                  trailing: [
                    if (currentQuery.isNotEmpty)
                      IconButton(
                        onPressed: () {
                          loadApps(null);
                          searchController.clear();
                          unfocusKeyboard();
                        },
                        icon: Icon(Icons.close),
                      ),
                  ],
                  onChanged: (query) {
                    setState(() {
                      loadApps(query);
                    });
                  },
                  backgroundColor: WidgetStatePropertyAll(
                    Theme.of(context).canvasColor,
                  ),
                ),
              ),
              if (fullAppList.isEmpty) Text('No results'),
              // Favorite apps are displayed here
              // TODO: IMPLEMENT THE RECENTLY OPENED APPS OR MOST USED APPS OR SUGGESTED APPS HERE (4 APPS)
              // All Apps gridview
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: GridView.builder(
                  clipBehavior: Clip.none,
                  // physics: NeverScrollableScrollPhysics(),
                  controller: widget.scrollController,
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    childAspectRatio: 0.95,
                    mainAxisSpacing: 24,
                  ),
                  itemCount: fullAppList.length,
                  itemBuilder: (context, index) {
                    AppInfo app = fullAppList[index];
                    return LongPressDraggable<AppInfo>(
                      onDragStarted: () {
                        widget.scrollController.animateTo(
                          0,
                          duration: Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      },
                      feedback: Image.memory(
                        app.iconBytes!,
                        height: 60,
                        width: 60,
                      ),
                      child: GestureDetector(
                        onTap: () {
                          unfocusKeyboard();
                          searchController.text == '';
                          loadApps(null);
                          if (app.packageName == 'com.example.flow_launcher') {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => Settings(),
                              ),
                            );
                          } else {
                            FlutterDeviceApps.openApp(app.packageName!);
                          }
                        },
                        // onLongPress: () {
                        //   // TODO: IMPLEMENT A POP UP MENU WITH THE APP OPTIONS AND OTHER OPTIONS LIKE APP INFO ETC
                        //   print("Long pressed on the Icon, show popup");
                        // },
                        child: Column(
                          children: [
                            if (app.iconBytes != null)
                              Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.shade900,
                                      offset: Offset(0.5, 0.5),
                                      blurRadius: 90,
                                    ),
                                  ],
                                ),
                                child: Image.memory(
                                  app.iconBytes!,
                                  height: 60,
                                  width: 60,
                                ),
                              )
                            else
                              const Icon(Icons.apps, size: 40),
                            const SizedBox(height: 4),
                            // We use Expanded to fix the Text overflow issues
                            Text(
                              app.appName!,
                              style: TextStyle(
                                fontWeight: FontWeight.w400,
                                color: Colors.white,
                                shadows: [
                                  Shadow(
                                    color: Colors.grey.shade900,
                                    offset: Offset(0.5, 0.5),
                                    blurRadius: 90,
                                  ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.clip,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Display the search online button here for other queries
              // 3. Online Search Button (Appears if results are empty)
              if (currentQuery.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).canvasColor,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: ListTile(
                      leading: Image.memory(
                        searchBarApp.iconBytes!,
                        height: 40,
                        width: 40,
                        fit: BoxFit.cover,
                      ),
                      title: Text('Search on Google'),
                      onTap: () {
                        searchController.clear();
                        loadApps(null);
                        unfocusKeyboard();
                        // Launch the native search intent
                        launchDefaultSearch(currentQuery);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
