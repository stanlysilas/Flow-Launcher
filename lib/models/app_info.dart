// File: lib/models/app_info.dart
// Note: This is an example to show how to handle the map
import 'dart:typed_data';

// import 'package:flutter_device_apps/flutter_device_apps.dart';
import 'package:hive_ce/hive.dart';

part 'app_info.g.dart';

@HiveType(typeId: 0)
class AppInfo {
  @HiveField(0)
  final String appName;
  @HiveField(1)
  final String packageName;
  @HiveField(2)
  final Uint8List? iconBytes;

  AppInfo({
    required this.appName,
    required this.packageName,
    this.iconBytes,
  });

  // This factory constructor is used to load from Hive
  factory AppInfo.fromMap(Map<String, dynamic> map) {
    return AppInfo(
      appName: map['appName'] as String,
      packageName: map['packageName'] as String,
      iconBytes: map['iconBytes'] as Uint8List?,
    );
  }

  // This method is used to save to Hive
  Map<String, dynamic> toMap() {
    return {
      'appName': appName,
      'packageName': packageName,
      'iconBytes': iconBytes,
    };
  }
}