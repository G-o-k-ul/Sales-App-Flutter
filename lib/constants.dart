
import 'package:flutter/material.dart';


const Color kPrimaryColor = Color(0xFF1565C0);   
const Color kSecondaryColor = Color(0xFF42A5F5); 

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
const EdgeInsets kPagePadding = EdgeInsets.all(16.0);

final BoxDecoration kPastelBackground = BoxDecoration(
  gradient: LinearGradient(
    colors: [
      Color(0xFFE3F2FD),
      Color(0xFFFFFFFF),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  ),
);
