// main.dart (FINAL - SINGLE FILE)
// ✅ Works with your current pubspec (NO extra UI packages)
// ✅ Premium Dark Theme + Better colors + Fixed CardThemeData
// ✅ Keeps your existing screens / flow

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
String currentUser = '';
String currentRole = '';
Future<Map<String, String>> analyzeWithGemini(String description) async {
  const apiKey = "AIzaSyCFhcJFm6JDoX9-lDEzH8qs-tV35d9QhGU";

  final cleanedDescription = description.trim();

  if (cleanedDescription.isEmpty) {
    return {
      "issueType": "other",
      "priority": "medium",
      "summary": "No description provided.",
    };
  }

  final url = Uri.parse(
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=$apiKey",
  );

  final prompt = """
You are an AI assistant for a university maintenance reporting system.

Your task is to analyze a maintenance issue description and return STRICT JSON ONLY.
Do not add markdown.
Do not add explanation.
Do not wrap the JSON in triple backticks.

Allowed issueType values only:
["device", "projector", "ac", "internet", "electricity", "printer", "other"]

Allowed priority values only:
["low", "medium", "high"]

Priority rules:
- "high" if the issue prevents class/lab work, involves electricity danger, full device failure, network outage, projector failure during teaching, or AC failure in severe conditions.
- "medium" if the issue affects work but has a workaround or partial failure.
- "low" if the issue is minor, cosmetic, slow, or non-blocking.

Summary rules:
- Must be short
- Maximum 12 words
- Clear and professional

Return this exact JSON structure:
{
  "issueType": "device",
  "priority": "medium",
  "summary": "Short professional summary"
}

Description:
$cleanedDescription
""";

  try {
    final response = await http.post(
      url,
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "contents": [
          {
            "parts": [
              {"text": prompt}
            ]
          }
        ],
        "generationConfig": {
          "temperature": 0.2,
          "topK": 20,
          "topP": 0.8,
          "maxOutputTokens": 150
        }
      }),
    );

    if (response.statusCode != 200) {
      return _localFallbackAnalysis(cleanedDescription);
    }

    final data = jsonDecode(response.body);

    final text = data["candidates"]?[0]?["content"]?["parts"]?[0]?["text"];
    if (text == null || text.toString().trim().isEmpty) {
      return _localFallbackAnalysis(cleanedDescription);
    }

    final cleanedText = text
        .toString()
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    Map<String, dynamic> result;
    try {
      result = jsonDecode(cleanedText);
    } catch (_) {
      return _localFallbackAnalysis(cleanedDescription);
    }

    final normalizedIssueType =
    _normalizeIssueType(result["issueType"]?.toString());
    final normalizedPriority =
    _normalizePriority(result["priority"]?.toString());
    final normalizedSummary =
    _normalizeSummary(result["summary"]?.toString(), cleanedDescription);

    return {
      "issueType": normalizedIssueType,
      "priority": normalizedPriority,
      "summary": normalizedSummary,
    };
  } catch (_) {
    return _localFallbackAnalysis(cleanedDescription);
  }
}

Map<String, String> _localFallbackAnalysis(String description) {
  final text = description.toLowerCase();

  String issueType = "other";
  String priority = "medium";

  if (text.contains("بروجكتر") ||
      text.contains("projector") ||
      text.contains("display")) {
    issueType = "projector";
  } else if (text.contains("مكيف") ||
      text.contains("تكييف") ||
      text.contains("ac") ||
      text.contains("air conditioner")) {
    issueType = "ac";
  } else if (text.contains("شبكة") ||
      text.contains("انترنت") ||
      text.contains("إنترنت") ||
      text.contains("wifi") ||
      text.contains("network") ||
      text.contains("internet")) {
    issueType = "internet";
  } else if (text.contains("كهرب") ||
      text.contains("تماس") ||
      text.contains("power") ||
      text.contains("electric")) {
    issueType = "electricity";
  } else if (text.contains("طابعة") ||
      text.contains("printer")) {
    issueType = "printer";
  } else if (text.contains("جهاز") ||
      text.contains("كمبيوتر") ||
      text.contains("حاسب") ||
      text.contains("pc") ||
      text.contains("computer") ||
      text.contains("screen") ||
      text.contains("monitor")) {
    issueType = "device";
  }

  if (text.contains("لا يعمل") ||
      text.contains("متعطل") ||
      text.contains("مطفي") ||
      text.contains("not working") ||
      text.contains("failed") ||
      text.contains("outage") ||
      text.contains("ماس") ||
      text.contains("تماس")) {
    priority = "high";
  } else if (text.contains("ضعيف") ||
      text.contains("slow") ||
      text.contains("sometimes") ||
      text.contains("يفصل") ||
      text.contains("مشكلة")) {
    priority = "medium";
  } else {
    priority = "low";
  }

  return {
    "issueType": issueType,
    "priority": priority,
    "summary": _generateSimpleSummary(description, issueType),
  };
}

String _normalizeIssueType(String? value) {
  const allowed = {
    "device",
    "projector",
    "ac",
    "internet",
    "electricity",
    "printer",
    "other",
  };

  final v = (value ?? "").trim().toLowerCase();

  if (allowed.contains(v)) return v;

  if (v.contains("project")) return "projector";
  if (v.contains("air") || v == "ac") return "ac";
  if (v.contains("net")) return "internet";
  if (v.contains("elect")) return "electricity";
  if (v.contains("print")) return "printer";
  if (v.contains("device") || v.contains("computer")) return "device";

  return "other";
}

String _normalizePriority(String? value) {
  final v = (value ?? "").trim().toLowerCase();

  if (v == "high" || v == "medium" || v == "low") return v;
  if (v.contains("urgent") || v.contains("critical")) return "high";
  if (v.contains("normal")) return "medium";

  return "medium";
}

String _normalizeSummary(String? value, String fallbackDescription) {
  final summary = (value ?? "").trim();

  if (summary.isEmpty) {
    return _generateSimpleSummary(fallbackDescription, "other");
  }

  if (summary.split(' ').length <= 12) {
    return summary;
  }

  return summary.split(' ').take(12).join(' ');
}

String _generateSimpleSummary(String description, String issueType) {
  switch (issueType) {
    case "projector":
      return "Projector issue reported in classroom.";
    case "ac":
      return "Air conditioning issue reported.";
    case "internet":
      return "Internet connectivity issue reported.";
    case "electricity":
      return "Electrical issue reported in room.";
    case "printer":
      return "Printer malfunction reported.";
    case "device":
      return "Device malfunction reported.";
    default:
      return description.split(' ').take(12).join(' ');
  }
}

// ***************************************************************
// ---------------------- Main & App Setup ----------------------
// ***************************************************************

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  FirebaseMessaging messaging = FirebaseMessaging.instance;
  await messaging.requestPermission(alert: true, badge: true, sound: true);

  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    if (message.notification != null) {
      // ignore: avoid_print
      print('Notification: ${message.notification!.title} - ${message.notification!.body}');
    }
  });

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();

  static _MyAppState? of(BuildContext context) => context.findAncestorStateOfType<_MyAppState>();
}

class _MyAppState extends State<MyApp> {
  Locale _locale = const Locale('ar');

  void setLocale(Locale value) => setState(() => _locale = value);

  // ✅ Premium Dark Colors
  static const _bg = Color(0xFF0B1220);
  static const _surface = Color(0xFF0F1B2D);
  static const _surface2 = Color(0xFF12233A);
  static const _primary = Color(0xFF4F8CFF);
  static const _secondary = Color(0xFFFFB74D);
  static const _danger = Color(0xFFFF5C5C);
  static const _success = Color(0xFF46D17E);

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primary,
      brightness: Brightness.dark,
      primary: _primary,
      secondary: _secondary,
      surface: _surface,
      background: _bg,
      error: _danger,
    );

    final baseTextTheme = ThemeData.dark(useMaterial3: true).textTheme;
    final cairoTextTheme = GoogleFonts.cairoTextTheme(baseTextTheme).apply(
      bodyColor: Colors.white,
      displayColor: Colors.white,
    );

    final theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: _bg,
      textTheme: cairoTextTheme,
      fontFamily: GoogleFonts.cairo().fontFamily,

      // ✅ Fix your previous issue: use CardThemeData
      cardTheme: CardThemeData(
        color: _surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withOpacity(0.06)),
        ),
        margin: const EdgeInsets.symmetric(vertical: 8),
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: _surface,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _surface2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.08))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withOpacity(0.08))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _primary, width: 1.5)),
        labelStyle: GoogleFonts.cairo(color: Colors.white70),
        hintStyle: GoogleFonts.cairo(color: Colors.white38),
        prefixIconColor: Colors.white70,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: _surface2,
        contentTextStyle: GoogleFonts.cairo(color: Colors.white),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: _surface,
        indicatorColor: _primary.withOpacity(0.18),
        labelTextStyle: MaterialStateProperty.resolveWith((states) {
          final isSelected = states.contains(MaterialState.selected);
          return GoogleFonts.cairo(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? _primary : Colors.white70,
          );
        }),
        iconTheme: MaterialStateProperty.resolveWith((states) {
          final isSelected = states.contains(MaterialState.selected);
          return IconThemeData(color: isSelected ? _primary : Colors.white70);
        }),
      ),
    );

    return MaterialApp(
      title: 'نظام البلاغات',
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: _locale,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ar'), Locale('en')],
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/home': (context) => const StudentShell(),
        '/college_selection': (context) => const CollegeSelectionScreen(),
        '/reports': (context) => const ReportsScreen(),
        '/maintenance_dashboard': (context) => const MaintenanceDashboardScreen(),
        '/head_dashboard': (context) => const HeadDashboardScreen(),
        '/analytics': (context) => const ReportAnalyticsScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/head_reports') {
          final args = settings.arguments as Map<String, String>?;
          return MaterialPageRoute(
            builder: (context) => HODReviewScreen(filterType: args?['filterType'] ?? 'all'),
          );
        }
        return null;
      },
    );
  }
}

// ***************************************************************
// ---------------------- Small UI Helpers -----------------------
// ***************************************************************

class PremiumBackground extends StatelessWidget {
  final Widget child;
  const PremiumBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // simple premium gradient without extra packages
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0B1220),
            Color(0xFF08101B),
          ],
        ),
      ),
      child: child,
    );
  }
}

class InfoChip extends StatelessWidget {
  final String text;
  final Color color;
  const InfoChip({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(text, style: GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
    );
  }
}

// ***************************************************************
// ---------------------- Student Shell --------------------------
// ***************************************************************

class StudentShell extends StatefulWidget {
  const StudentShell({super.key});

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    final pages = <Widget>[
      const StudentHomeTab(),
      const CollegeSelectionScreen(),
      const ReportsScreen(),
      const StudentProfileTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(_titleForIndex(_index, isArabic)),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => Navigator.pushReplacementNamed(context, '/'),
            tooltip: isArabic ? 'تسجيل خروج' : 'Logout',
          ),
        ],
      ),
      body: PremiumBackground(child: pages[_index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (v) => setState(() => _index = v),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: isArabic ? 'الرئيسية' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_circle_outline),
            selectedIcon: const Icon(Icons.add_circle),
            label: isArabic ? 'بلاغ جديد' : 'New',
          ),
          NavigationDestination(
            icon: const Icon(Icons.list_alt_outlined),
            selectedIcon: const Icon(Icons.list_alt),
            label: isArabic ? 'بلاغاتي' : 'My Reports',
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: isArabic ? 'حسابي' : 'Profile',
          ),
        ],
      ),
    );
  }

  String _titleForIndex(int i, bool isArabic) {
    switch (i) {
      case 0:
        return isArabic ? 'الرئيسية' : 'Home';
      case 1:
        return isArabic ? 'بلاغ جديد' : 'New Report';
      case 2:
        return isArabic ? 'بلاغاتي' : 'My Reports';
      case 3:
        return isArabic ? 'حسابي' : 'Profile';
      default:
        return isArabic ? 'نظام البلاغات' : 'Reports System';
    }
  }
}

class StudentHomeTab extends StatelessWidget {
  const StudentHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final cs = Theme.of(context).colorScheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              isArabic ? 'أهلاً بك' : 'Welcome',
              style: GoogleFonts.cairo(fontSize: 28, fontWeight: FontWeight.w900, color: cs.primary),
            ),
            const SizedBox(height: 8),
            Text(
              isArabic ? 'اختر من الأسفل ما تريد فعله' : 'Choose an action from below',
              style: GoogleFonts.cairo(fontSize: 14, color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: cs.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isArabic
                            ? 'ملاحظة: البلاغات المتكررة لنفس الغرفة لن تُقبل إذا كانت قيد المراجعة/الصيانة.'
                            : 'Note: Duplicate reports for the same room will be blocked while under review/maintenance.',
                        style: GoogleFonts.cairo(fontSize: 13, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StudentProfileTab extends StatelessWidget {
  const StudentProfileTab({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const SizedBox(height: 10),
          CircleAvatar(
            radius: 42,
            backgroundColor: cs.primary.withOpacity(0.15),
            child: Icon(Icons.person, size: 46, color: cs.primary),
          ),
          const SizedBox(height: 12),
          Text(isArabic ? 'مستخدم تجريبي' : 'Demo User', style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('ahmed', style: GoogleFonts.cairo(color: Colors.white70)),
          const SizedBox(height: 18),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(isArabic ? 'تغيير اللغة' : 'Switch Language', style: GoogleFonts.cairo()),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    final newLocale = isArabic ? const Locale('en') : const Locale('ar');
                    MyApp.of(context)?.setLocale(newLocale);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.analytics_outlined),
                  title: Text(isArabic ? 'الإحصائيات' : 'Analytics', style: GoogleFonts.cairo()),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pushNamed(context, '/analytics'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ***************************************************************
// ---------------------- Data Model -----------------------------
// ***************************************************************

class Report {
  final String id;
  final String college;
  final String roomType;
  final String roomNumber;
  final String? deviceNumber;
  final String description;
  final String status;
  final String? maintenanceReport;
  final String? userId;
  final String? assignedTo;
  final String? hodReviewComment;
  final DateTime createdAt;
  final DateTime? handledAt;
  final String? reportImageUrl;
  final String? maintenanceReportImageUrl;

  Report({
    required this.id,
    required this.college,
    required this.roomType,
    required this.roomNumber,
    this.deviceNumber,
    required this.description,
    required this.status,
    this.maintenanceReport,
    this.userId,
    this.assignedTo,
    this.hodReviewComment,
    required this.createdAt,
    this.handledAt,
    this.reportImageUrl,
    this.maintenanceReportImageUrl,
  });

  factory Report.fromMap(String id, Map<String, dynamic> data) {
    final createdAt = data['createdAt'] as Timestamp?;
    final handledAt = data['handledAt'] as Timestamp?;

    return Report(
      id: id,
      college: data['college'] ?? '',
      roomType: data['roomType'] ?? '',
      roomNumber: data['roomNumber'] ?? '',
      deviceNumber: data['deviceNumber'],
      description: data['description'] ?? '',
      status: data['status'] ?? '',
      maintenanceReport: data['maintenanceReport'],
      userId: data['userId'],
      assignedTo: data['assignedTo'],
      hodReviewComment: data['hodReviewComment'],
      createdAt: createdAt?.toDate() ?? DateTime.now(),
      handledAt: handledAt?.toDate(),
      reportImageUrl: data['reportImageUrl'],
      maintenanceReportImageUrl: data['maintenanceReportImageUrl'],
    );
  }
}

// ***************************************************************
// ---------------------- Status Helpers -------------------------
// ***************************************************************

Color getStatusColor(String status) {
  switch (status) {
    case 'قيد المراجعة':
    case 'Under Review':
      return const Color(0xFFFFB74D);
    case 'قيد الصيانة':
    case 'Under Maintenance':
      return const Color(0xFF4F8CFF);
    case 'تم الإصلاح':
    case 'Repaired':
      return const Color(0xFF46D17E);
    case 'تصعيد':
    case 'Escalated':
      return const Color(0xFFFF5C5C);
    case 'مغلق':
    case 'Closed':
      return Colors.grey;
    default:
      return Colors.grey;
  }
}

String translateStatus(String status) {
  switch (status) {
    case 'قيد المراجعة':
      return 'Under Review';
    case 'قيد الصيانة':
      return 'Under Maintenance';
    case 'تم الإصلاح':
      return 'Repaired';
    case 'تصعيد':
      return 'Escalated';
    case 'مغلق':
      return 'Closed';
    case 'Under Review':
      return 'قيد المراجعة';
    case 'Under Maintenance':
      return 'قيد الصيانة';
    case 'Repaired':
      return 'تم الإصلاح';
    case 'Escalated':
      return 'تصعيد';
    case 'Closed':
      return 'مغلق';
    default:
      return status;
  }
}

// ***************************************************************
// ---------------------- Login Screen ---------------------------
// ***************************************************************

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  void _signIn(BuildContext context, String username, String password) {
    if (username == 'ahmed' && password == '1234') {
      currentUser = 'ahmed';
      currentRole = 'student';
      Navigator.pushReplacementNamed(context, '/home');
    } else if (username == 'ali' && password == '1234') {
      currentUser = 'ali';
      currentRole = 'maintenance';
      Navigator.pushReplacementNamed(context, '/maintenance_dashboard');
    } else if (username == 'khalid' && password == '1234') {
      currentUser = 'khalid';
      currentRole = 'manager';
      Navigator.pushReplacementNamed(context, '/head_dashboard');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'اسم المستخدم أو كلمة المرور غير صحيحة.',
            style: GoogleFonts.cairo(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final user = TextEditingController();
    final pass = TextEditingController();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: PremiumBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          Text('lab smart ai', style: GoogleFonts.cairo(fontSize: 54, fontWeight: FontWeight.w900, color: cs.primary)),
                          Text(isArabic ? 'نظام البلاغات التقنية' : 'Technical Reporting System', style: GoogleFonts.cairo(color: Colors.white70)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: user,
                      textAlign: isArabic ? TextAlign.right : TextAlign.left,
                      decoration: InputDecoration(labelText: isArabic ? 'اسم المستخدم' : 'Username', prefixIcon: const Icon(Icons.person)),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pass,
                      obscureText: true,
                      textAlign: isArabic ? TextAlign.right : TextAlign.left,
                      decoration: InputDecoration(labelText: isArabic ? 'كلمة المرور' : 'Password', prefixIcon: const Icon(Icons.lock)),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => _signIn(context, user.text.trim(), pass.text.trim()),
                      icon: const Icon(Icons.login),
                      label: Text(isArabic ? 'تسجيل الدخول' : 'Login'),
                    ),
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: () {
                        final newLocale = isArabic ? const Locale('en') : const Locale('ar');
                        MyApp.of(context)?.setLocale(newLocale);
                      },
                      child: Text(isArabic ? 'English' : 'العربية', style: GoogleFonts.cairo(color: cs.primary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ***************************************************************
// ---------------------- CollegeSelectionScreen -----------------
// ***************************************************************

class CollegeSelectionScreen extends StatelessWidget {
  const CollegeSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isArabic ? 'الرجاء اختيار الكلية التي يتواجد بها العطل:' : 'Please select the college where the fault is located:',
                style: GoogleFonts.cairo(fontSize: 16, color: Colors.white70),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              _buildCollegeButton(context, isArabic ? 'كلية إدارة الأعمال' : 'College of Business Administration', Icons.business_center),
              const SizedBox(height: 12),
              _buildCollegeButton(context, isArabic ? 'كلية الآداب' : 'College of Arts', Icons.palette),
              const SizedBox(height: 12),
              _buildCollegeButton(context, isArabic ? 'كلية العلوم' : 'College of Science', Icons.science),
              const SizedBox(height: 12),
              _buildCollegeButton(context, isArabic ? 'كلية علوم الحاسب والهندسة' : 'College of Computer Science and Engineering', Icons.computer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCollegeButton(BuildContext context, String collegeName, IconData icon) {
    return ElevatedButton.icon(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportScreen(
            roomType: 'room', // نوع عام
            college: collegeName,
          ),
        ),
      ),
      icon: Icon(icon),
      label: Text(collegeName, style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

// ***************************************************************
// ---------------------- RoomTypeSelectionScreen ----------------
// ***************************************************************

class RoomTypeSelectionScreen extends StatelessWidget {
  final String collegeName;
  const RoomTypeSelectionScreen({super.key, required this.collegeName});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'اختر نوع القاعة' : 'Select Room Type'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
      ),
      body: PremiumBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isArabic ? 'الكلية المختارة: $collegeName' : 'Selected College: $collegeName',
                  style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportScreen(roomType: 'lab', college: collegeName))),
                  icon: const Icon(Icons.laptop_windows),
                  label: Text(isArabic ? 'قاعة عملي' : 'Lab Room'),
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportScreen(roomType: 'theory', college: collegeName))),
                  icon: const Icon(Icons.meeting_room),
                  label: Text(isArabic ? 'قاعة نظري' : 'Theory Room'),
                  style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 16)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ***************************************************************
// ---------------------- ReportScreen (Form) --------------------
// ***************************************************************

class ReportScreen extends StatefulWidget {
  final String roomType;
  final String college;
  const ReportScreen({super.key, required this.roomType, required this.college});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final TextEditingController _roomController = TextEditingController();
  final TextEditingController _deviceController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  XFile? _imageFile;
  bool _isUploading = false;
  String? _selectedIssueType;
  bool _isOtherSelected = false;
  final TextEditingController _otherIssueController = TextEditingController();

  final List<String> _issueTypes = [
    'جهاز لا يعمل',
    'بروجكتر',
    'تكييف',
    'إنترنت',
    'كهرباء',
    'طابعة',
    'غير ذلك',
  ];
  String? _selectedRoomCategory;
  bool _isOtherRoomCategory = false;
  final TextEditingController _otherRoomCategoryController = TextEditingController();

  final List<String> _roomCategories = [
    'G',
    'F',
    'S',
    'غير ذلك',
  ];

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    setState(() => _imageFile = image);
  }

  Future<void> _submitReport() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (_roomController.text.isEmpty || _descController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'الرجاء تعبئة جميع الحقول المطلوبة (رقم الموقع ووصف المشكلة).'
                : 'Please fill all required fields (Location Number and Problem Description).',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final roomNumber = _roomController.text.trim();
    final description = _descController.text.trim();

    setState(() => _isUploading = true);

    try {
      final ai = await analyzeWithGemini(description);

      final duplicateCheck = await FirebaseFirestore.instance
          .collection('reports')
          .where('college', isEqualTo: widget.college)
          .where('roomNumber', isEqualTo: roomNumber)
          .limit(1)
          .get();

      if (duplicateCheck.docs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isArabic
                  ? 'يوجد بالفعل بلاغ قيد المراجعة أو الصيانة لهذه الغرفة.'
                  : 'A similar report is already under review or maintenance for this room.',
              style: GoogleFonts.cairo(),
            ),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      String? imageUrl;

      if (_imageFile != null) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('reports_images/${DateTime.now().millisecondsSinceEpoch}.jpg');

        UploadTask uploadTask;

        if (kIsWeb) {
          final bytes = await _imageFile!.readAsBytes();
          uploadTask = storageRef.putData(
            bytes,
            SettableMetadata(contentType: 'image/jpeg'),
          );
        } else {
          uploadTask = storageRef.putFile(File(_imageFile!.path));
        }

        final snapshot = await uploadTask.whenComplete(() {});
        imageUrl = await snapshot.ref.getDownloadURL();
      }

      await FirebaseFirestore.instance.collection('reports').add({
        'college': widget.college,
        'roomType': _selectedRoomCategory,
        'roomNumber': roomNumber,
        'deviceNumber': _selectedRoomCategory == 'G' &&
            _deviceController.text.trim().isNotEmpty
            ? _deviceController.text.trim()
            : null,
        'description': description,
        'manualIssueType': _selectedIssueType == 'غير ذلك'
            ? _otherIssueController.text.trim()
            : _selectedIssueType,
        'issueType': ai['issueType'],
        'priority': ai['priority'],
        'aiSummary': ai['summary'],
        'status': isArabic ? 'قيد المراجعة' : 'Under Review',
        'createdAt': FieldValue.serverTimestamp(),
        'reportImageUrl': imageUrl,
        'userId': currentUser,
      });

      final reportDetails = <String, String?>{
        'college': widget.college,
        'roomType': _selectedRoomCategory,
        'roomNumber': roomNumber,
        'deviceNumber': _selectedRoomCategory == 'G' &&
            _deviceController.text.trim().isNotEmpty
            ? _deviceController.text.trim()
            : null,
        'description': description,
        'manualIssueType': _selectedIssueType == 'غير ذلك'
            ? _otherIssueController.text.trim()
            : _selectedIssueType,
        'issueType': ai['issueType'],
        'priority': ai['priority'],
        'summary': ai['summary'],
        'reportImageUrl': imageUrl,
      };

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ReportConfirmationScreen(reportDetails: reportDetails),
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'حدث خطأ في قاعدة البيانات: ${e.code}'
                : 'Database error: ${e.code}',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'حدث خطأ غير متوقع: $e'
                : 'An unexpected error occurred: $e',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final title = isArabic
        ? (widget.roomType == 'lab' ? 'رفع بلاغ في معمل' : 'رفع بلاغ في قاعة')
        : (widget.roomType == 'lab' ? 'Submit Report (Lab)' : 'Submit Report (Theory)');

    final roomLabel = isArabic
        ? (widget.roomType == 'lab' ? 'رقم المعمل' : 'رقم القاعة')
        : (widget.roomType == 'lab' ? 'Lab Number' : 'Room Number');

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
      ),
      body: PremiumBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(isArabic ? 'الكلية' : 'College', widget.college, Icons.location_city),
                      _buildInfoRow(isArabic ? 'النوع' : 'Type', widget.roomType == 'lab' ? (isArabic ? 'معمل' : 'Lab') : (isArabic ? 'قاعة' : 'Theory'), Icons.class_outlined),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _roomController,
                textAlign: isArabic ? TextAlign.right : TextAlign.left,
                decoration: InputDecoration(
                  labelText: roomLabel,
                  prefixIcon: const Icon(Icons.numbers),
                ),
              ),
              const SizedBox(height: 12),


    TextField(
    controller: _roomController,
    textAlign: isArabic ? TextAlign.right : TextAlign.left,
    decoration: InputDecoration(
    labelText: roomLabel,
    prefixIcon: const Icon(Icons.numbers),
    ),
    ),

    const SizedBox(height: 12),

    /// ✅ نوع القاعة (G / F / S)
    DropdownButtonFormField<String>(
    value: _selectedRoomCategory,
    items: _roomCategories.map((type) {
    return DropdownMenuItem<String>(
    value: type,
    child: Text(type),
    );
    }).toList(),
    onChanged: (value) {
    setState(() {
    _selectedRoomCategory = value;
    });
    },
    decoration: InputDecoration(
    labelText: isArabic ? 'نوع القاعة' : 'Room Type',
    prefixIcon: const Icon(Icons.meeting_room),
    ),
    ),

    const SizedBox(height: 12),

    /// 🔥 يظهر فقط إذا G
    if (_selectedRoomCategory == 'G') ...[
    TextField(
    controller: _deviceController,
    textAlign: isArabic ? TextAlign.right : TextAlign.left,
    decoration: InputDecoration(
    labelText: isArabic ? 'رقم الجهاز' : 'Device Number',
    prefixIcon: const Icon(Icons.desktop_windows),
    ),
    ),
    const SizedBox(height: 12),
    ],

    /// ✅ نوع المشكلة
    DropdownButtonFormField<String>(
    value: _selectedIssueType,
    items: _issueTypes.map((type) {
    return DropdownMenuItem<String>(
    value: type,
    child: Text(type),
    );
    }).toList(),
    onChanged: (value) {
    setState(() {
    _selectedIssueType = value;
    _isOtherSelected = value == 'غير ذلك';
    if (value != 'غير ذلك') {
    _otherIssueController.clear();
    }
    });
    },
    decoration: InputDecoration(
    labelText: isArabic ? 'نوع المشكلة' : 'Issue Type',
    prefixIcon: const Icon(Icons.category),
    ),
    ),

    const SizedBox(height: 12),

    if (_isOtherSelected) ...[
    TextField(
    controller: _otherIssueController,
    textAlign: isArabic ? TextAlign.right : TextAlign.left,
    decoration: InputDecoration(
    labelText: isArabic ? 'اكتب نوع المشكلة' : 'Write issue type',
    prefixIcon: const Icon(Icons.edit),
    ),
    ),
    const SizedBox(height: 12),
    ],

    /// ✅ الوصف
    TextField(
    controller: _descController,
    maxLines: 4,
    textAlign: isArabic ? TextAlign.right : TextAlign.left,
    decoration: InputDecoration(
    labelText: isArabic ? 'وصف المشكلة بالتفصيل' : 'Detailed Problem Description',
    alignLabelWithHint: true,
    ),
    ),

    const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.camera_alt),
                        label: Text(_imageFile == null ? (isArabic ? 'إضافة صورة (اختياري)' : 'Add Image (Optional)') : (isArabic ? 'تغيير الصورة' : 'Change Image')),
                      ),
                      if (_imageFile != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: kIsWeb
                                ? Image.network(
                              _imageFile!.path,
                              height: 170,
                              fit: BoxFit.cover,
                            )
                                : Image.file(
                              File(_imageFile!.path),
                              height: 170,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _isUploading ? null : _submitReport,
                icon: _isUploading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.send),
                label: Text(isArabic ? 'إرسال البلاغ' : 'Submit Report'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white70),
          const SizedBox(width: 8),
          Text('$label: ', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white70)),
          Expanded(child: Text(value, style: GoogleFonts.cairo(color: Colors.white))),
        ],
      ),
    );
  }
}

extension on Query<Map<String, dynamic>> {
  collection(String s) {}
}

// ***************************************************************
// ---------------------- ReportConfirmationScreen ---------------
// ***************************************************************

class ReportConfirmationScreen extends StatelessWidget {
  final Map<String, String?> reportDetails;
  const ReportConfirmationScreen({super.key, required this.reportDetails});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final priority = reportDetails['priority'];
    final summary = reportDetails['summary'];
    final issueType = reportDetails['issueType'];

    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'تم إرسال البلاغ' : 'Report Sent'), automaticallyImplyLeading: false),
      body: PremiumBackground(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline, color: Color(0xFF46D17E), size: 92),
                const SizedBox(height: 12),
                Text(isArabic ? 'شكراً لك!' : 'Thank you!', style: GoogleFonts.cairo(fontSize: 24, fontWeight: FontWeight.w900, color: const Color(0xFF46D17E))),
                const SizedBox(height: 8),
                Text(
                  isArabic ? 'تم إرسال بلاغك بنجاح. سيتم مراجعته وتعيين فني له قريباً.' : 'Your report has been submitted successfully. It will be reviewed and assigned to a technician soon.',
                  style: GoogleFonts.cairo(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        _row(isArabic ? 'الكلية' : 'College', reportDetails['college'] ?? ''),
                        _row(isArabic ? 'رقم الموقع' : 'Location No.', reportDetails['roomNumber'] ?? ''),
                        if (reportDetails['deviceNumber'] != null) _row(isArabic ? 'رقم الجهاز' : 'Device No.', reportDetails['deviceNumber']!),
                        _row(isArabic ? 'الوصف' : 'Description', reportDetails['description'] ?? '', big: true),
                        const SizedBox(height: 12),

                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  isArabic ? 'تحليل الذكاء الاصطناعي' : 'AI Analysis',
                                  style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),

                                const SizedBox(height: 10),

                                _row(
                                  isArabic ? 'نوع المشكلة (AI)' : 'AI Issue Type',
                                  reportDetails['issueType'] ?? '-',
                                ),

                                _row(
                                  isArabic ? 'الأولوية' : 'Priority',
                                  reportDetails['priority'] ?? '-',
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  isArabic ? 'الملخص' : 'Summary',
                                  style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white70,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  reportDetails['summary'] ?? '-',
                                  style: GoogleFonts.cairo(color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false),
                  icon: const Icon(Icons.home),
                  label: Text(isArabic ? 'العودة للرئيسية' : 'Return to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool big = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white70)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withOpacity(0.06)),
            ),
            child: Text(value, style: GoogleFonts.cairo(color: Colors.white, fontSize: big ? 14 : 13)),
          ),
        ],
      ),
    );
  }
}

// ***************************************************************
// ---------------------- ReportsScreen (Student List) ------------
// ***************************************************************

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final String currentUserId = currentUser;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('reports').where('userId', isEqualTo: currentUserId).orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text(isArabic ? 'حدث خطأ في تحميل البيانات.' : 'Error loading data.', style: GoogleFonts.cairo()));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox, size: 70, color: Colors.white.withOpacity(0.3)),
                const SizedBox(height: 12),
                Text(isArabic ? 'لا توجد بلاغات حاليًا.' : 'No reports found.', style: GoogleFonts.cairo(fontSize: 16, color: Colors.white70)),
              ],
            ),
          );
        }

        final reports = snapshot.data!.docs.map((doc) => Report.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: reports.length,
          itemBuilder: (context, index) {
            final report = reports[index];
            return _buildReportCard(context, report, isArabic, isHOD: false, isMaintenance: false);
          },
        );
      },
    );
  }
}

// ***************************************************************
// ---------------------- ReportDetailScreen ----------------------
// ***************************************************************

class ReportDetailScreen extends StatelessWidget {
  final Report report;
  final bool isMaintenance;
  final bool isHOD;
  const ReportDetailScreen({super.key, required this.report, this.isMaintenance = false, this.isHOD = false});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'تفاصيل البلاغ' : 'Report Details'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
      ),
      body: PremiumBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isArabic ? 'حالة البلاغ:' : 'Report Status:', style: GoogleFonts.cairo(color: Colors.white70)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: getStatusColor(report.status)),
                          const SizedBox(width: 10),
                          Text(report.status, style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.bold, color: getStatusColor(report.status))),
                        ],
                      ),
                      const Divider(height: 24),
                      _detailRow(isArabic ? 'الكلية' : 'College', report.college),
                      _detailRow(isArabic ? 'الموقع' : 'Location', report.roomNumber),
                      if (report.deviceNumber != null) _detailRow(isArabic ? 'الجهاز' : 'Device', report.deviceNumber!),
                      _detailRow(isArabic ? 'وقت الإنشاء' : 'Created At', DateFormat('yyyy-MM-dd hh:mm a', 'ar_SA').format(report.createdAt)),
                      if (report.assignedTo != null) _detailRow(isArabic ? 'الفني المعين' : 'Assigned To', report.assignedTo!),
                      if (report.handledAt != null) _detailRow(isArabic ? 'وقت المعالجة' : 'Handled At', DateFormat('yyyy-MM-dd hh:mm a', 'ar_SA').format(report.handledAt!)),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isArabic ? 'وصف المشكلة:' : 'Problem Description:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(report.description, style: GoogleFonts.cairo(color: Colors.white70)),
                      if (report.reportImageUrl != null) ...[
                        const SizedBox(height: 12),
                        Text(isArabic ? 'صورة البلاغ:' : 'Report Image:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(report.reportImageUrl!, height: 180, fit: BoxFit.cover),
                        ),
                      ],
                      if (report.maintenanceReport != null && report.maintenanceReport!.isNotEmpty) ...[
                        const Divider(height: 24),
                        Text(isArabic ? 'تقرير الصيانة:' : 'Maintenance Report:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: const Color(0xFF46D17E))),
                        const SizedBox(height: 6),
                        Text(report.maintenanceReport!, style: GoogleFonts.cairo(fontStyle: FontStyle.italic, color: Colors.white70)),
                        if (report.maintenanceReportImageUrl != null) ...[
                          const SizedBox(height: 12),
                          Text(isArabic ? 'صورة بعد الإصلاح:' : 'Image After Repair:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(report.maintenanceReportImageUrl!, height: 180, fit: BoxFit.cover),
                          ),
                        ],
                      ],
                      if (report.hodReviewComment != null && report.hodReviewComment!.isNotEmpty) ...[
                        const Divider(height: 24),
                        Text(isArabic ? 'ملاحظات رئيس القسم:' : 'HOD Review:', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.purpleAccent)),
                        const SizedBox(height: 6),
                        Text(report.hodReviewComment!, style: GoogleFonts.cairo(fontStyle: FontStyle.italic, color: Colors.purple[200])),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              if (isMaintenance && report.status == (isArabic ? 'قيد المراجعة' : 'Under Review'))
                _maintenanceButton(context, isArabic, report.id, take: true),

              if (isMaintenance &&
                  report.status == (isArabic ? 'قيد الصيانة' : 'Under Maintenance') &&
                  report.assignedTo == 'ali') ...[
                _maintenanceButton(context, isArabic, report.id, take: false),

                const SizedBox(height: 10),

                ElevatedButton.icon(
                  onPressed: () => _showManagerRequestDialog(context, report.id, isArabic),
                  icon: const Icon(Icons.request_page),
                  label: Text(isArabic ? 'رفع طلب للمدير' : 'Send Request to Manager'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFB74D),
                    foregroundColor: Colors.black,
                  ),
                ),
              ],

              if (isHOD && report.status == (isArabic ? 'تصعيد' : 'Escalated'))
                _managerActions(context, isArabic, report.id)
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text('$label: ', style: GoogleFonts.cairo(fontWeight: FontWeight.bold, color: Colors.white70)),
          Expanded(child: Text(value, style: GoogleFonts.cairo(color: Colors.white))),
        ],
      ),
    );
  }

  Widget _maintenanceButton(BuildContext context, bool isArabic, String reportId, {required bool take}) {
    if (take) {
      return ElevatedButton.icon(
        onPressed: () => _updateReportStatus(context, reportId, isArabic ? 'قيد الصيانة' : 'Under Maintenance', isArabic, assignedTo: 'ali'),
        icon: const Icon(Icons.build_circle),
        label: Text(isArabic ? 'تولي البلاغ والبدء بالصيانة' : 'Take Report and Start Maintenance'),
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFFB74D), foregroundColor: Colors.black),
      );
    }
    return ElevatedButton.icon(
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MaintenanceActionScreen(reportId: reportId))),
      icon: const Icon(Icons.check_circle),
      label: Text(isArabic ? 'إنهاء الصيانة وإرسال التقرير' : 'Finish Maintenance and Submit Report'),
      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF46D17E), foregroundColor: Colors.black),
    );
  }

  Widget _managerActions(BuildContext context, bool isArabic, String reportId) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [

        // ✅ اعتماد
        ElevatedButton.icon(
          onPressed: () async {
            await FirebaseFirestore.instance
                .collection('reports')
                .doc(reportId)
                .update({
              'managerRequest.status': 'approved',
              'managerRequest.decision': 'approved',
              'status': isArabic ? 'قيد الصيانة' : 'Under Maintenance',
            });
          },
          icon: const Icon(Icons.check_circle),
          label: Text(isArabic ? 'اعتماد الطلب' : 'Approve Request'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
          ),
        ),

        const SizedBox(height: 10),

        // ❌ رفض
        ElevatedButton.icon(
          onPressed: () async {
            await FirebaseFirestore.instance
                .collection('reports')
                .doc(reportId)
                .update({
              'managerRequest.status': 'rejected',
              'managerRequest.decision': 'rejected',
            });
          },
          icon: const Icon(Icons.cancel),
          label: Text(isArabic ? 'رفض الطلب' : 'Reject Request'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red,
          ),
        ),

        const SizedBox(height: 10),

        // 💬 طلب تفاصيل
        ElevatedButton.icon(
          onPressed: () {
            _showManagerReplyDialog(context, reportId, isArabic);
          },
          icon: const Icon(Icons.message),
          label: Text(isArabic ? 'طلب تفاصيل' : 'Request Details'),
        ),
      ],
    );
  }

  Future<void> _showManagerDecisionDialog(
      BuildContext context,
      String reportId,
      bool isArabic, {
        required String decision,
      }) async {
    final replyController = TextEditingController();

    String title;
    String newStatus;

    if (decision == 'approved') {
      title = isArabic ? 'اعتماد الطلب' : 'Approve Request';
      newStatus = isArabic ? 'قيد الصيانة' : 'Under Maintenance';
    } else if (decision == 'rejected') {
      title = isArabic ? 'رفض الطلب' : 'Reject Request';
      newStatus = isArabic ? 'قيد الصيانة' : 'Under Maintenance';
    } else {
      title = isArabic ? 'طلب تفاصيل إضافية' : 'Need More Details';
      newStatus = isArabic ? 'تصعيد' : 'Escalated';
    }

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          title,
          style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: replyController,
          maxLines: 4,
          textAlign: isArabic ? TextAlign.right : TextAlign.left,
          decoration: InputDecoration(
            labelText: isArabic ? 'اكتب رد المدير' : 'Write manager reply',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (replyController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isArabic ? 'اكتب رد المدير أولاً.' : 'Write manager reply first.',
                      style: GoogleFonts.cairo(),
                    ),
                  ),
                );
                return;
              }

              await FirebaseFirestore.instance
                  .collection('reports')
                  .doc(reportId)
                  .update({
                'managerRequest.status': 'answered',
                'managerRequest.decision': decision,
                'managerRequest.reply': replyController.text.trim(),
                'managerRequest.repliedAt': FieldValue.serverTimestamp(),
                'managerRequest.repliedBy': currentUser,
                'status': newStatus,
                'handledAt': FieldValue.serverTimestamp(),
              });

              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isArabic ? 'تم إرسال رد المدير.' : 'Manager reply sent.',
                      style: GoogleFonts.cairo(),
                    ),
                  ),
                );
              }
            },
            child: Text(isArabic ? 'إرسال' : 'Send'),
          ),
        ],
      ),
    );
  }
  Future<void> _showManagerReplyDialog(
      BuildContext context,
      String reportId,
      bool isArabic,
      ) async {

    final replyController = TextEditingController();

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isArabic ? 'رد المدير' : 'Manager Reply'),
        content: TextField(
          controller: replyController,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: isArabic ? 'اكتب الرد' : 'Write reply',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(isArabic ? 'إلغاء' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('reports')
                  .doc(reportId)
                  .update({
                'managerRequest.reply': replyController.text,
                'managerRequest.repliedAt': FieldValue.serverTimestamp(),
              });

              Navigator.pop(context);
            },
            child: Text(isArabic ? 'إرسال' : 'Send'),
          ),
        ],
      ),
    );
  }
  Future<void> _showManagerRequestDialog(
      BuildContext context,
      String reportId,
      bool isArabic,
      ) async {
    String requestType = 'اعتماد مالي';
    final messageController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                isArabic ? 'رفع طلب للمدير' : 'Send Request to Manager',
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: requestType,
                    items: const [
                      DropdownMenuItem(
                        value: 'اعتماد مالي',
                        child: Text('اعتماد مالي'),
                      ),
                      DropdownMenuItem(
                        value: 'قطع غيار',
                        child: Text('قطع غيار'),
                      ),
                      DropdownMenuItem(
                        value: 'شراء جهاز',
                        child: Text('شراء جهاز'),
                      ),
                      DropdownMenuItem(
                        value: 'دعم من جهة أخرى',
                        child: Text('دعم من جهة أخرى'),
                      ),
                      DropdownMenuItem(
                        value: 'تعذر الإصلاح',
                        child: Text('تعذر الإصلاح'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          requestType = value;
                        });
                      }
                    },
                    decoration: InputDecoration(
                      labelText: isArabic ? 'نوع الطلب' : 'Request Type',
                    ),
                  ),

                  const SizedBox(height: 12),

                  TextField(
                    controller: messageController,
                    maxLines: 4,
                    textAlign: isArabic ? TextAlign.right : TextAlign.left,
                    decoration: InputDecoration(
                      labelText: isArabic
                          ? 'اشرح سبب الطلب'
                          : 'Explain the request reason',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(isArabic ? 'إلغاء' : 'Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (messageController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isArabic
                                ? 'اكتب سبب الطلب أولاً.'
                                : 'Please write the request reason.',
                            style: GoogleFonts.cairo(),
                          ),
                        ),
                      );
                      return;
                    }

                    await FirebaseFirestore.instance
                        .collection('reports')
                        .doc(reportId)
                        .update({
                      'managerRequest': {
                        'type': requestType,
                        'message': messageController.text.trim(),
                        'status': 'pending',
                        'decision': '',
                        'reply': '',
                        'createdBy': currentUser,
                        'createdAt': FieldValue.serverTimestamp(),
                        'repliedAt': null,
                      },
                      'status': isArabic ? 'تصعيد' : 'Escalated',
                      'handledAt': FieldValue.serverTimestamp(),
                    });

                    if (context.mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            isArabic
                                ? 'تم رفع الطلب للمدير.'
                                : 'Request sent to manager.',
                            style: GoogleFonts.cairo(),
                          ),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  },
                  child: Text(isArabic ? 'إرسال' : 'Send'),
                ),
              ],
            );
          },
        );
      },
    );
  }
  Future<void> _showHODReviewDialog(BuildContext context, String reportId, bool isArabic, {required bool isEscalate}) async {
    final comment = TextEditingController();
    final actionText = isEscalate ? (isArabic ? 'تصعيد' : 'Escalate') : (isArabic ? 'إغلاق' : 'Close');
    final status = isEscalate ? (isArabic ? 'تصعيد' : 'Escalated') : (isArabic ? 'مغلق' : 'Closed');

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isArabic ? 'إجراء $actionText' : '$actionText Action', style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: comment,
            maxLines: 3,
            decoration: InputDecoration(labelText: isArabic ? 'ملاحظات رئيس القسم (مطلوب)' : 'HOD Comments (Required)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(isArabic ? 'إلغاء' : 'Cancel')),
            ElevatedButton(
              onPressed: () {
                if (comment.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isArabic ? 'الرجاء إضافة ملاحظة.' : 'Please add a comment.')));
                  return;
                }
                _updateReportStatus(context, reportId, status, isArabic, hodComment: comment.text.trim());
                Navigator.pop(context);
              },
              child: Text(actionText),
            ),
          ],
        );
      },
    );
  }

  Future<void> _updateReportStatus(BuildContext context, String reportId, String newStatus, bool isArabic, {String? assignedTo, String? hodComment}) async {
    try {
      final data = <String, dynamic>{
        'status': newStatus,
        'handledAt': FieldValue.serverTimestamp(),
      };
      if (assignedTo != null) data['assignedTo'] = assignedTo;
      if (hodComment != null) data['hodReviewComment'] = hodComment;

      await FirebaseFirestore.instance.collection('reports').doc(reportId).update(data);

      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'تم تحديث الحالة إلى: $newStatus' : 'Status updated to: $newStatus', style: GoogleFonts.cairo()),
        backgroundColor: getStatusColor(newStatus),
      ));
    } on FirebaseException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(isArabic ? 'خطأ قاعدة البيانات: ${e.code}' : 'Database error: ${e.code}', style: GoogleFonts.cairo()),
        backgroundColor: Colors.red,
      ));
    }
  }
}

// ***************************************************************
// ---------------------- Report Card Helper ----------------------
// ***************************************************************

Widget _buildReportCard(BuildContext context, Report report, bool isArabic, {bool isMaintenance = false, bool isHOD = false}) {
  final statusColor = getStatusColor(report.status);
  final statusText = isArabic ? report.status : translateStatus(report.status);
  final isReviewRequired = isHOD && (report.status == (isArabic ? 'تم الإصلاح' : 'Repaired') || report.status == (isArabic ? 'تصعيد' : 'Escalated'));

  return Card(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(color: isReviewRequired ? Colors.red.shade400 : statusColor.withOpacity(0.35), width: isReviewRequired ? 2.5 : 1.2),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report, isMaintenance: isMaintenance, isHOD: isHOD)));
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.location_on, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${report.college} - ${report.roomNumber}',
                    style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.white54),
              ],
            ),
            const Divider(height: 16),
            Text(
              isArabic ? 'الوصف: ${report.description}' : 'Description: ${report.description}',
              style: GoogleFonts.cairo(fontSize: 13, color: Colors.white70),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InfoChip(text: statusText, color: statusColor),
                Text(DateFormat('yyyy-MM-dd', 'ar_SA').format(report.createdAt), style: GoogleFonts.cairo(fontSize: 12, color: Colors.white54)),
              ],
            ),
            if (report.assignedTo != null && (isMaintenance || isHOD))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(isArabic ? 'الفني: ${report.assignedTo}' : 'Assigned: ${report.assignedTo}', style: GoogleFonts.cairo(fontSize: 12, color: Colors.white60)),
              ),
          ],
        ),
      ),
    ),
  );
}

// ***************************************************************
// ---------------------- Maintenance Screens --------------------
// ***************************************************************

class MaintenanceReportList extends StatelessWidget {
  final String statusFilter;
  final String currentMaintenanceUser;

  const MaintenanceReportList({super.key, required this.statusFilter, required this.currentMaintenanceUser});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    Query query = FirebaseFirestore.instance.collection('reports').orderBy('createdAt', descending: true);

    final statusUnderReview = isArabic ? 'قيد المراجعة' : 'Under Review';
    final statusUnderMaintenance = isArabic ? 'قيد الصيانة' : 'Under Maintenance';
    final statusRepaired = isArabic ? 'تم الإصلاح' : 'Repaired';

    if (statusFilter == 'new') {
      query = query.where('status', isEqualTo: statusUnderReview);
    } else if (statusFilter == 'in_progress') {
      query = query.where('status', isEqualTo: statusUnderMaintenance).where('assignedTo', isEqualTo: currentMaintenanceUser);
    } else if (statusFilter == 'completed') {
      query = query.where('status', isEqualTo: statusRepaired).where('assignedTo', isEqualTo: currentMaintenanceUser);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return Center(child: Text(isArabic ? 'خطأ: ${snapshot.error}' : 'Error: ${snapshot.error}', style: GoogleFonts.cairo()));

        final reports = snapshot.data!.docs.map((doc) => Report.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();

        if (reports.isEmpty) {
          return Center(child: Text(isArabic ? 'لا توجد بيانات.' : 'No data.', style: GoogleFonts.cairo(color: Colors.white70)));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: reports.length,
          itemBuilder: (context, index) => _buildReportCard(context, reports[index], isArabic, isMaintenance: true),
        );
      },
    );
  }
}

class MaintenanceDashboardScreen extends StatefulWidget {
  const MaintenanceDashboardScreen({super.key});

  @override
  State<MaintenanceDashboardScreen> createState() => _MaintenanceDashboardScreenState();
}

class _MaintenanceDashboardScreenState extends State<MaintenanceDashboardScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String currentMaintenanceUser = 'ali';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'لوحة تحكم الصيانة' : 'Maintenance Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.analytics), onPressed: () => Navigator.pushNamed(context, '/analytics')),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Navigator.pushReplacementNamed(context, '/')),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelStyle: GoogleFonts.cairo(fontWeight: FontWeight.bold),
          tabs: [
            Tab(text: isArabic ? 'جديدة' : 'New', icon: const Icon(Icons.add_alert)),
            Tab(text: isArabic ? 'قيد الإصلاح' : 'In Progress', icon: const Icon(Icons.build_circle)),
            Tab(text: isArabic ? 'المُنجزة' : 'Completed', icon: const Icon(Icons.assignment_turned_in)),
          ],
        ),
      ),
      body: PremiumBackground(
        child: TabBarView(
          controller: _tabController,
          children: [
            MaintenanceReportList(statusFilter: 'new', currentMaintenanceUser: currentMaintenanceUser),
            MaintenanceReportList(statusFilter: 'in_progress', currentMaintenanceUser: currentMaintenanceUser),
            MaintenanceReportList(statusFilter: 'completed', currentMaintenanceUser: currentMaintenanceUser),
          ],
        ),
      ),
    );
  }
}

class MaintenanceActionScreen extends StatefulWidget {
  final String reportId;
  const MaintenanceActionScreen({super.key, required this.reportId});

  @override
  State<MaintenanceActionScreen> createState() => _MaintenanceActionScreenState();
}

class _MaintenanceActionScreenState extends State<MaintenanceActionScreen> {
  final TextEditingController _reportController = TextEditingController();
  XFile? _imageFile;
  bool _isSubmitting = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    setState(() => _imageFile = image);
  }
  Future<void> _submitCompletion() async {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    if (_reportController.text.isEmpty || _imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'الرجاء كتابة تقرير الصيانة وإضافة صورة بعد الإصلاح.'
                : 'Please write the maintenance report and add an after-repair image.',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('maintenance_images/${DateTime.now().millisecondsSinceEpoch}.jpg');

      UploadTask uploadTask;

      if (kIsWeb) {
        final bytes = await _imageFile!.readAsBytes();
        uploadTask = storageRef.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
      } else {
        uploadTask = storageRef.putFile(File(_imageFile!.path));
      }

      final snapshot = await uploadTask.whenComplete(() {});
      final imageUrl = await snapshot.ref.getDownloadURL();

      final newStatus = isArabic ? 'تم الإصلاح' : 'Repaired';

      await FirebaseFirestore.instance
          .collection('reports')
          .doc(widget.reportId)
          .update({
        'status': newStatus,
        'maintenanceReport': _reportController.text.trim(),
        'maintenanceReportImageUrl': imageUrl,
        'handledAt': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'تم تحديث حالة البلاغ إلى: تم الإصلاح.'
                : 'Report status updated to: Repaired.',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: getStatusColor(newStatus),
        ),
      );

      if (context.mounted) {
        Navigator.popUntil(context, ModalRoute.withName('/maintenance_dashboard'));
      }
    } on FirebaseException catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic
                ? 'خطأ قاعدة البيانات: ${e.code}'
                : 'Database error: ${e.code}',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isArabic ? 'خطأ غير متوقع: $e' : 'Unexpected error: $e',
            style: GoogleFonts.cairo(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'إنهاء الصيانة' : 'Complete Maintenance'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context)),
      ),
      body: PremiumBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isArabic ? 'الرجاء إعداد تقرير الصيانة وإرفاق صورة بعد الإصلاح.' : 'Please prepare the maintenance report and attach an after-repair image.',
                style: GoogleFonts.cairo(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _reportController,
                maxLines: 5,
                textAlign: isArabic ? TextAlign.right : TextAlign.left,
                decoration: InputDecoration(labelText: isArabic ? 'تقرير الصيانة بالتفصيل' : 'Detailed Maintenance Report', prefixIcon: const Icon(Icons.description)),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.camera_alt),
                        label: Text(
                          _imageFile == null
                              ? (isArabic ? 'إضافة صورة بعد الإصلاح' : 'Add After-Repair Image')
                              : (isArabic ? 'تغيير الصورة' : 'Change Image'),
                        ),
                      ),
                      if (_imageFile != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: kIsWeb
                                ? Image.network(
                              _imageFile!.path,
                              height: 180,
                              fit: BoxFit.cover,
                            )
                                : Image.file(
                              File(_imageFile!.path),
                              height: 180,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitCompletion,
                icon: _isSubmitting
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.send),
                label: Text(isArabic ? 'تأكيد الإنهاء والإرسال' : 'Confirm Finish and Submit'),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF46D17E), foregroundColor: Colors.black),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ***************************************************************
// ---------------------- Head of Dept. Screens ------------------
// ***************************************************************

class HeadDashboardScreen extends StatefulWidget {
  const HeadDashboardScreen({super.key});

  @override
  State<HeadDashboardScreen> createState() => _HeadDashboardScreenState();
}

class _HeadDashboardScreenState extends State<HeadDashboardScreen> {
  Map<String, int> _reportCounts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchReportCounts());
  }

  Future<void> _fetchReportCounts() async {
    if (!mounted) return;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    setState(() => _isLoading = true);

    try {
      final querySnapshot = await FirebaseFirestore.instance.collection('reports').get();
      final reports = querySnapshot.docs.map((doc) => Report.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();

      final statusInProgress = isArabic ? 'قيد الصيانة' : 'Under Maintenance';
      final statusRepaired = isArabic ? 'تم الإصلاح' : 'Repaired';
      final statusEscalated = isArabic ? 'تصعيد' : 'Escalated';
      final statusUnderReview = isArabic ? 'قيد المراجعة' : 'Under Review';

      final Map<String, int> displayCounts = {
        isArabic ? 'إجمالي البلاغات' : 'Total Reports': reports.length,
        isArabic ? 'قيد المعالجة' : 'In Progress': reports.where((r) => r.status == statusInProgress || r.status == statusUnderReview).length,
        isArabic ? 'مُصلحة بانتظار الإغلاق' : 'Repaired Pending Close': reports.where((r) => r.status == statusRepaired).length,
        isArabic ? 'تصعيد' : 'Escalated': reports.where((r) => r.status == statusEscalated).length,
      };

      setState(() {
        _reportCounts = displayCounts;
        _isLoading = false;
      });
    } catch (e) {
      // ignore: avoid_print
      print('Error fetching HOD report counts: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _statCard(String title, int count, Color color, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withOpacity(0.35))),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(NumberFormat.compact().format(count), style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final reviewStatuses = [isArabic ? 'تم الإصلاح' : 'Repaired', isArabic ? 'تصعيد' : 'Escalated'];

    final cards = [
      {'title': isArabic ? 'إجمالي البلاغات' : 'Total Reports', 'key': isArabic ? 'إجمالي البلاغات' : 'Total Reports', 'color': Colors.blue, 'icon': Icons.all_inclusive},
      {'title': isArabic ? 'قيد المعالجة' : 'In Progress', 'key': isArabic ? 'قيد المعالجة' : 'In Progress', 'color': Colors.orange, 'icon': Icons.build_circle},
      {'title': isArabic ? 'مُصلحة بانتظار الإغلاق' : 'Repaired Pending Close', 'key': isArabic ? 'مُصلحة بانتظار الإغلاق' : 'Repaired Pending Close', 'color': const Color(0xFF46D17E), 'icon': Icons.check_circle},
      {'title': isArabic ? 'تصعيد' : 'Escalated', 'key': isArabic ? 'تصعيد' : 'Escalated', 'color': Colors.red, 'icon': Icons.report_problem},
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(isArabic ? 'لوحة تحكم رئيس القسم' : 'HOD Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.analytics), onPressed: () => Navigator.pushNamed(context, '/analytics')),
          IconButton(icon: const Icon(Icons.logout), onPressed: () => Navigator.pushReplacementNamed(context, '/')),
        ],
      ),
      body: PremiumBackground(
        child: RefreshIndicator(
          onRefresh: _fetchReportCounts,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isArabic ? 'ملخص حالات البلاغات' : 'Reports Status Summary', style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),

                _isLoading
                    ? const Center(child: Padding(padding: EdgeInsets.all(30), child: CircularProgressIndicator()))
                    : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.7,
                  ),
                  itemCount: cards.length,
                  itemBuilder: (context, i) {
                    final c = cards[i];
                    final count = _reportCounts[c['key']] ?? 0;
                    return _statCard(c['title'] as String, count, c['color'] as Color, c['icon'] as IconData);
                  },
                ),

                const SizedBox(height: 16),
                const Divider(height: 10),

                Text(
                  isArabic ? 'بلاغات بانتظار مراجعتك النهائية' : 'Reports awaiting final review',
                  style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.orangeAccent),
                ),
                const SizedBox(height: 12),

                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('reports').where('status', whereIn: reviewStatuses).orderBy('createdAt', descending: true).snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                    if (snapshot.hasError) return Center(child: Text(isArabic ? 'حدث خطأ.' : 'Error.', style: GoogleFonts.cairo(color: Colors.red)));

                    final reports = snapshot.data!.docs.map((doc) => Report.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();

                    if (reports.isEmpty) {
                      return Center(child: Text(isArabic ? 'لا توجد بلاغات.' : 'No reports.', style: GoogleFonts.cairo(color: Colors.white70)));
                    }

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: reports.length,
                      itemBuilder: (context, index) => _buildReportCard(context, reports[index], isArabic, isHOD: true),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HODReviewScreen extends StatelessWidget {
  final String filterType; // 'all' or 'review'
  const HODReviewScreen({super.key, required this.filterType});

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    final title = filterType == 'review'
        ? (isArabic ? 'بلاغات للمراجعة (مُصلحة/مُصعدة)' : 'Reports for Review (Repaired/Escalated)')
        : (isArabic ? 'جميع بلاغات النظام' : 'All System Reports');

    final reviewStatuses = [isArabic ? 'تم الإصلاح' : 'Repaired', isArabic ? 'تصعيد' : 'Escalated'];
    Query query = FirebaseFirestore.instance.collection('reports').orderBy('createdAt', descending: true);

    return Scaffold(
      appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context))),
      body: PremiumBackground(
        child: StreamBuilder<QuerySnapshot>(
          stream: query.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Text(isArabic ? 'حدث خطأ.' : 'Error.', style: GoogleFonts.cairo()));

            final allReports = snapshot.data!.docs.map((doc) => Report.fromMap(doc.id, doc.data() as Map<String, dynamic>)).toList();
            final filtered = filterType == 'review' ? allReports.where((r) => reviewStatuses.contains(r.status)).toList() : allReports;

            if (filtered.isEmpty) return Center(child: Text(isArabic ? 'لا توجد بلاغات.' : 'No reports.', style: GoogleFonts.cairo(color: Colors.white70)));

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filtered.length,
              itemBuilder: (context, index) => _buildReportCard(context, filtered[index], isArabic, isHOD: true),
            );
          },
        ),
      ),
    );
  }
}

// ***************************************************************
// ---------------------- Analytics Screen -----------------------
// ***************************************************************

class ReportAnalyticsScreen extends StatelessWidget {
  const ReportAnalyticsScreen({super.key});

  List<Color> get collegeColors => [Colors.blue.shade700, Colors.orange.shade700, Colors.green.shade700, Colors.red.shade700];

  String _getCollegeTitleText(double value, bool isArabic, List<String> keys) {
    if (value.toInt() < keys.length) {
      final full = keys[value.toInt()];
      if (!isArabic) return full;
      if (full == 'كلية إدارة الأعمال') return 'إدارة الأعمال';
      if (full == 'كلية علوم الحاسب والهندسة') return 'حاسب وهندسة';
      return full.replaceAll('كلية ', '');
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'إحصائيات البلاغات' : 'Report Analytics')),
      body: PremiumBackground(
        child: FutureBuilder<QuerySnapshot>(
          future: FirebaseFirestore.instance.collection('reports').get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return Center(child: Text(isArabic ? 'خطأ في الإحصائيات.' : 'Analytics error.', style: GoogleFonts.cairo(color: Colors.red)));

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Center(child: Text(isArabic ? 'لا توجد بيانات.' : 'No data.', style: GoogleFonts.cairo(color: Colors.white70)));
            }

            final counts = <String, int>{};
            final all = snapshot.data!.docs.map((d) => Report.fromMap(d.id, d.data() as Map<String, dynamic>)).toList();
            for (final r in all) {
              counts[r.college] = (counts[r.college] ?? 0) + 1;
            }

            final keys = counts.keys.toList();
            final maxVal = counts.values.reduce(math.max);

            final barGroups = keys.asMap().entries.map((e) {
              final i = e.key;
              final name = e.value;
              final count = counts[name]!;
              final color = collegeColors[i % collegeColors.length];
              return BarChartGroupData(
                x: i,
                barRods: [BarChartRodData(toY: count.toDouble(), width: 16, color: color, borderRadius: BorderRadius.circular(6))],
              );
            }).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isArabic ? 'توزيع البلاغات حسب الكلية' : 'Reports Distribution by College', style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text(isArabic ? 'إجمالي البلاغات: ${all.length}' : 'Total Reports: ${all.length}', style: GoogleFonts.cairo(color: Colors.white70)),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: SizedBox(
                        height: 320,
                        child: BarChart(
                          BarChartData(
                            maxY: (maxVal * 1.2).toDouble(),
                            barGroups: barGroups,
                            titlesData: FlTitlesData(
                              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 42,
                                  getTitlesWidget: (value, meta) => Padding(
                                    padding: const EdgeInsets.only(top: 10),
                                    child: Text(_getCollegeTitleText(value, isArabic, keys), style: GoogleFonts.cairo(fontSize: 10, color: Colors.white70)),
                                  ),
                                ),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 30,
                                  getTitlesWidget: (value, meta) => Text(value.toInt().toString(), style: GoogleFonts.cairo(fontSize: 10, color: Colors.white70)),
                                ),
                              ),
                            ),
                            gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (v) => FlLine(color: Colors.white.withOpacity(0.08), strokeWidth: 0.6)),
                            borderData: FlBorderData(show: true, border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.15)), left: BorderSide(color: Colors.white.withOpacity(0.15)))),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
