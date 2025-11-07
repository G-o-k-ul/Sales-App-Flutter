// lib/constants.dart
import 'package:flutter/material.dart';

// Colors
const Color kPrimaryColor = Color(0xFF1565C0);   // Corporate Blue
const Color kSecondaryColor = Color(0xFF42A5F5); // Lighter Blue

// Text Styles
const TextStyle kAppBarTitleStyle = TextStyle(
  color: Colors.white,
  fontSize: 20,
  fontWeight: FontWeight.bold,
);

const TextStyle kPageTitleStyle = TextStyle(
  fontSize: 22,
  fontWeight: FontWeight.bold,
  color: Colors.black87,
);

// Padding
const EdgeInsets kPagePadding = EdgeInsets.all(16.0);

// Decorations
final BoxDecoration kPastelBackground = BoxDecoration(
  gradient: LinearGradient(
    colors: [
      Color(0xFFE3F2FD), // Light pastel blue
      Color(0xFFFFFFFF), // White
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);
