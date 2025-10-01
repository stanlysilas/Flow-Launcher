// New method to build the custom menu card
import 'dart:ui';

import 'package:flow_launcher/screens/settings/settings.dart';
import 'package:flow_launcher/services/wallpaper_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

Widget _buildCustomMenuCard(BuildContext context) {
  // We use Material and ClipRRect to create the single, blurred card effect
  return Material(
    color: Colors.transparent, // Required to show the Stack/BackdropFilter
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15), // The Frosted Glass Effect
        child: Container(
          width: 240, // Fixed width for the menu
          // Semi-transparent black for the dark, modern look
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7), 
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. WALLPAPER PREVIEW AREA (The row of small images)
              _buildWallpaperPreviewRow(context),

              // Horizontal divider below the preview
              const Divider(height: 1, thickness: 0.5, color: Colors.white30),
              
              // 2. MENU ITEMS (The list)
              _buildMenuItem(context, Icons.widgets_outlined, 'Widgets', () {
                // Logic for Widgets
                const MethodChannel platform = MethodChannel('com.example.flow_launcher/launcher');
                try {
                  platform.invokeMethod('addWidgets');
                } on PlatformException catch (e) {
                  print("Failed to add widgets: '${e.message}'.");
                }
                Navigator.of(context).pop(); // Close dialog
              }),
              _buildMenuItem(context, Icons.apps_outlined, 'Apps list', () {
                // Logic for Apps List (e.g., open app drawer fully)
                Navigator.of(context).pop(); // Close dialog
              }),
              _buildMenuItem(context, Icons.settings_outlined, 'Home settings', () {
                // Logic for Settings
                Navigator.of(context).pop(); // Close dialog
                Navigator.of(context).push(MaterialPageRoute(builder: (context) => Settings()));
              }),
              
              // Add padding at the bottom
              const SizedBox(height: 8), 
            ],
          ),
        ),
      ),
    ),
  );
}

// Helper: Builds the horizontal row of small images at the top
Widget _buildWallpaperPreviewRow(BuildContext context) {
  // You would use actual wallpaper snippets here
  return Padding(
    padding: const EdgeInsets.all(16.0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildImagePlaceholder(Colors.orangeAccent, true),
            _buildImagePlaceholder(Colors.blueAccent, false),
            _buildImagePlaceholder(Colors.teal, false),
          ],
        ),
        const SizedBox(height: 10),
        _buildMenuItem(context, Icons.palette_outlined, 'Wallpaper & style', () {
          // Logic for Wallpaper
          WallpaperService.setWallpaper();
          Navigator.of(context).pop(); // Close dialog
        }),
      ],
    ),
  );
}

// Helper: Builds a single, clickable menu item
Widget _buildMenuItem(BuildContext context, IconData icon, String title, VoidCallback onTap) {
  return InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 16),
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ],
      ),
    ),
  );
}

// Helper: Builds the placeholder for the small wallpaper image snippets
Widget _buildImagePlaceholder(Color color, bool isSelected) {
  return Container(
    width: 50,
    height: 70,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
      border: isSelected ? Border.all(color: Colors.white, width: 3) : null,
    ),
    child: isSelected 
        ? const Icon(Icons.check, color: Colors.white, size: 20)
        : null,
  );
}