import 'package:flow_launcher/screens/settings/general.dart';
import 'package:flutter/material.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsState();
}

class _SettingsState extends State<Settings> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  // This method is called whenever the app's lifecycle state changes.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // The app has just returned to the foreground.
      // Go to the homescreen if user is in the settings screen.
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: CustomScrollView(
        slivers: [
          // The Main Sliver AppBar
          SliverAppBar(
            automaticallyImplyLeading: false,
            forceMaterialTransparency: true, // TODO: TESTING
            expandedHeight: 150,
            flexibleSpace: FlexibleSpaceBar(
              title: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10.0),
                child: Text('Settings'),
              ),
            ),
          ),
          // All the Settings are displayed below
          // About the app settings
          SliverToBoxAdapter(
            child: Column(
              children: [
                // General Settings option
                Container(
                  margin: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 2,
                    bottom: 1,
                  ),
                  child: ListTile(
                    tileColor: Theme.of(context).colorScheme.tertiary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                        bottomLeft: Radius.circular(2),
                        bottomRight: Radius.circular(2),
                      ),
                    ),
                    leading: Icon(Icons.tune),
                    title: Text('General'),
                    subtitle: Text('Colours, icon packs and more'),
                    // iconColor: Colors.white,
                    textColor: Colors.white,
                    // Navigate to the general settings page
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => GeneralSettings(),
                      ),
                    ),
                  ),
                ),
                // About Flow Launcher option
                Container(
                  margin: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 2,
                    bottom: 2,
                  ),
                  child: ListTile(
                    tileColor: Theme.of(context).colorScheme.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(2),
                        topRight: Radius.circular(2),
                        bottomLeft: Radius.circular(16),
                        bottomRight: Radius.circular(16),
                      ),
                    ),
                    leading: Icon(Icons.info_outline),
                    title: Text('About'),
                    subtitle: Text('Flow Launcher - Pre Alpha'),
                    // iconColor: Colors.white,
                    textColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
