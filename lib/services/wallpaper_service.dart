import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

// A service class to handle wallpaper-related logic.
class WallpaperService {
  // We'll keep the MethodChannel instance here.
  static const MethodChannel _platform = MethodChannel(
    'com.example.flow_launcher/launcher',
  );

  // A public method to get the wallpaper.
  static Future<Uint8List?> getWallpaper() async {
    // First, request the storage permission.
    var status = await Permission.manageExternalStorage.request();

    if (status.isGranted) {
      // Permission granted, now call the native method.
      try {
        final Uint8List? wallpaperBytes = await _platform.invokeMethod(
          'getWallpaper',
        );
        return wallpaperBytes;
      } on PlatformException catch (e) {
        print("Failed to get wallpaper: '${e.message}'.");
        return null;
      }
    } else {
      // Permission denied, return null.
      return null;
    }
  }

  // A public method to set the wallpaper.
  static Future<Uint8List?> setWallpaper() async {
    // Try to set the wallpaper
    try {
      final Uint8List? wallpaperBytes = await _platform.invokeMethod(
        'setWallpaper',
      );
      return wallpaperBytes;
    } on PlatformException catch (e) {
      print("Failed to set wallpaper: ${e.message}.");
      return null;
    }
  }
}
