
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:share_plus/share_plus.dart';

// ============================================================
// FIREBASE INITIALIZATION
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();

    await FirebaseAppCheck.instance.activate(
      providerAndroid: AndroidDebugProvider(
        debugToken: const String.fromEnvironment(
          'APP_CHECK_DEBUG_TOKEN',
        ),
      ),
    );

    runApp(const AcrossAI());
  } catch (error) {
    runApp(FirebaseErrorApp(error: error.toString()));
  }
}

// ============================================================
// APP COLORS - DARK THEME
// ============================================================

const navy = Color(0xFF101B35);
const cardColor = Color(0xFF263653);
const blue = Color(0xFF1877F2);
const purple = Color(0xFF8657F5);
const aqua = Color(0xFF20C9B7);
const darkBackground = Color(0xFF0B1428);

final auth = FirebaseAuth.instance;
final db = FirebaseFirestore.instance;

// ============================================================
// EXPORT SERVICE
// ============================================================

Future<void> exportTextFile(
  BuildContext context,
  String content,
  String fileName,
) async {
  if (content.trim().isEmpty) return;

  try {
    await SharePlus.instance.share(
      ShareParams(
        title: 'Across AI Result',
        files: [
          XFile.fromData(
            utf8.encode(content),
            mimeType: 'text/plain',
          ),
        ],
        fileNameOverrides: [fileName],
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }
}

// ============================================================
// SHARED AI SERVICE
// ============================================================

class AcrossAIService {
  static const String modelName = 'gemini-3.5-flash-lite';

  static Future<String> generate(String instruction) async {
    final model = FirebaseAI.googleAI().generativeModel(
      model: modelName,
    );

    final response = await model.generateContent([
      Content.text(instruction),
    ]);

    final result = response.text;

    if (result == null || result.trim().isEmpty) {
      throw Exception('AI returned an empty response.');
    }

    return result.trim();
  }
}

// ============================================================
// FIRESTORE DATABASE SERVICE
// ============================================================

class AcrossDatabaseService {
  static CollectionReference<Map<String, dynamic>> userCreations(
    String uid,
  ) {
    return db
        .collection('users')
        .doc(uid)
        .collection('creations');
  }

  static Future<DocumentReference<Map<String, dynamic>>> savePrompt({
    required String uid,
    required String serviceType,
    required String serviceName,
    required String prompt,
  }) async {
    final reference = userCreations(uid).doc();

    await reference.set({
      'serviceType': serviceType,
      'serviceName': serviceName,
      'prompt': prompt,
      'status': 'generating',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return reference;
  }

  static Future<void> saveResult({
    required DocumentReference<Map<String, dynamic>> reference,
    required String result,
  }) async {
    await reference.update({
      'generatedResult': result,
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> saveFailure({
    required DocumentReference<Map<String, dynamic>> reference,
    required String error,
  }) async {
    await reference.update({
      'status': 'failed',
      'error': error,
      'completedAt': FieldValue.serverTimestamp(),
    });
  }
}

// ============================================================
// MAIN APP
// ============================================================

class AcrossAI extends StatelessWidget {
  const AcrossAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Across AI',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: darkBackground,
        primaryColor: blue,
        colorScheme: const ColorScheme.dark(
          primary: aqua,
          secondary: purple,
          surface: cardColor,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        cardColor: cardColor,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardColor,
          labelStyle: const TextStyle(color: Colors.white70),
          hintStyle: const TextStyle(color: Colors.white54),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: aqua),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: cardColor,
          contentTextStyle: TextStyle(color: Colors.white),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

// ============================================================
// FIREBASE ERROR PAGE
// ============================================================

class FirebaseErrorApp extends StatelessWidget {
  final String error;

  const FirebaseErrorApp({
    super.key,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        backgroundColor: navy,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText(
              'Firebase initialization failed:\n\n$error',
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// AUTH GATE
// ============================================================

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        if (snapshot.hasData) {
          return const HomeDashboard();
        }

        return const LoginPage();
      },
    );
  }
}

// ============================================================
// LOADING PAGE
// ============================================================

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: darkBackground,
      body: Center(
        child: CircularProgressIndicator(color: aqua),
      ),
    );
  }
}

// ============================================================
// LOGIN AND REGISTER
// ============================================================

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isRegister = false;
  bool loading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (email.isEmpty || password.length < 6) {
      showMessage(
        'Email राख्नुहोस् र Password कम्तीमा 6 अक्षरको हुनुपर्छ।',
      );
      return;
    }

    setState(() => loading = true);

    try {
      UserCredential result;

      if (isRegister) {
        result = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        await db.collection('users').doc(result.user!.uid).set({
          'email': email,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        result = await auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        await db.collection('users').doc(result.user!.uid).set({
          'email': email,
          'lastLogin': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Authentication error');
    } catch (e) {
      showMessage('Error: $e');
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkBackground,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 65,
                  color: aqua,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Across AI',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isRegister ? 'Create your account' : 'Welcome back',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 35),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: loading ? null : submit,
                  child: loading
                      ? const CircularProgressIndicator()
                      : Text(isRegister ? 'REGISTER' : 'LOGIN'),
                ),
              ),
              TextButton(
                onPressed: loading
                    ? null
                    : () => setState(() {
                          isRegister = !isRegister;
                        }),
                child: Text(
                  isRegister
                      ? 'Already have an account? Login'
                      : 'New user? Create an account',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// HOME DASHBOARD
// ============================================================

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeContent(),
      const CreationsPage(),
      const ProfilePage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Across AI',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => selectedIndex = 2),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: IndexedStack(
        index: selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: (index) => setState(() => selectedIndex = index),
        backgroundColor: navy,
        selectedItemColor: aqua,
        unselectedItemColor: Colors.white54,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_open),
            label: 'Creations',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// HOME CONTENT
// ============================================================

class HomeContent extends StatelessWidget {
  const HomeContent({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          const Text(
            'YOUR IDEAS.',
            style: TextStyle(
              fontSize: 31,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Text(
            'YOUR AI.',
            style: TextStyle(
              fontSize: 31,
              fontWeight: FontWeight.bold,
              color: aqua,
            ),
          ),
          const Text(
            'Create something amazing today.',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 28),
          const Text(
            'Three Powerful AI Creators',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Application Creator',
            description:
                'Create app plans, UI designs and Flutter source code.',
            icon: Icons.phone_android,
            color: blue,
            tag: 'CREATE APPLICATIONS',
            onTap: () => openService(context, 'application'),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Music Creator',
            description:
                'Create original songs, lyrics and composition plans.',
            icon: Icons.music_note,
            color: purple,
            tag: 'CREATE MUSIC',
            onTap: () => openService(context, 'music'),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Video Creator',
            description:
                'Create stories, characters, scenes and video prompts.',
            icon: Icons.video_library,
            color: aqua,
            tag: 'CREATE VIDEOS',
            onTap: () => openService(context, 'video'),
          ),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [blue, purple],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.auto_awesome, size: 30),
                SizedBox(height: 12),
                Text(
                  'Imagine. Create. Achieve.',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 5),
                Text('One platform. Three powerful AI creators.'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'This version generates AI text, code, lyrics, '
              'stories and production prompts. Actual MP3, MP4 '
              'rendering and compiled APK creation need separate '
              'generation and build systems.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 25),
        ],
      ),
    );
  }
}

// ============================================================
// SERVICE CARD
// ============================================================

class ServiceCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String tag;
  final VoidCallback onTap;

  const ServiceCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.tag,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: color.withOpacity(0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const Spacer(),
                Icon(Icons.arrow_forward_rounded, color: color),
              ],
            ),
            const SizedBox(height: 17),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              description,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 15),
            Text(
              tag,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// OPEN SERVICE
// ============================================================

void openService(BuildContext context, String type) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ServiceDashboard(serviceType: type),
    ),
  );
}

// ============================================================
// SERVICE DASHBOARD
// ============================================================

class ServiceDashboard extends StatefulWidget {
  final String serviceType;

  const ServiceDashboard({
    super.key,
    required this.serviceType,
  });

  @override
  State<ServiceDashboard> createState() => _ServiceDashboardState();
}

class _ServiceDashboardState extends State<ServiceDashboard> {
  final promptController = TextEditingController();
  final extraController = TextEditingController();

  bool generating = false;
  String generatedResult = '';

  String language = 'Nepali';
  String musicStyle = 'Modern Folk';
  String musicMood = 'Emotional';
  String vocalStyle = 'Male and Female';
  String appPlatform = 'Android';
  String appComplexity = 'Advanced';
  String videoStyle = '3D Cartoon Animation';
  String videoDuration = '1 minute';
  String aspectRatio = '16:9';

  String get title {
    switch (widget.serviceType) {
      case 'application':
        return 'AI Application Creator';
      case 'music':
        return 'AI Music Creator';
      default:
        return 'AI Video Creator';
    }
  }

  Color get serviceColor {
    switch (widget.serviceType) {
      case 'application':
        return blue;
      case 'music':
        return purple;
      default:
        return aqua;
    }
  }

  IconData get serviceIcon {
    switch (widget.serviceType) {
      case 'application':
        return Icons.phone_android;
      case 'music':
        return Icons.music_note;
      default:
        return Icons.video_library;
    }
  }

  String get hint {
    switch (widget.serviceType) {
      case 'application':
        return 'Describe the application you want to build.';
      case 'music':
        return 'Describe the song or music you want to create.';
      default:
        return 'Describe the video story you want to produce.';
    }
  }

  @override
  void dispose() {
    promptController.dispose();
    extraController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ==========================================================
  // DROPDOWN
  // ==========================================================

  Widget optionDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.tune),
        ),
        dropdownColor: cardColor,
        items: options.map((option) {
          return DropdownMenuItem<String>(
            value: option,
            child: Text(option),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }

  // ==========================================================
  // SERVICE OPTIONS
  // ==========================================================

  Widget buildServiceOptions() {
    if (widget.serviceType == 'application') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'APPLICATION SETTINGS',
            style: TextStyle(
              color: blue,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 15),
          optionDropdown(
            label: 'Target Platform',
            value: appPlatform,
            options: [
              'Android',
              'Android and iOS',
              'Flutter Cross Platform',
            ],
            onChanged: (v) {
              if (v != null) setState(() => appPlatform = v);
            },
          ),
          optionDropdown(
            label: 'Development Level',
            value: appComplexity,
            options: [
              'Simple',
              'Intermediate',
              'Advanced',
              'Professional',
            ],
            onChanged: (v) {
              if (v != null) setState(() => appComplexity = v);
            },
          ),
          TextField(
            controller: extraController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Extra requirements (optional)',
              hintText: 'Example: Login, payment, admin panel...',
            ),
          ),
        ],
      );
    }

    if (widget.serviceType == 'music') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'MUSIC SETTINGS',
            style: TextStyle(
              color: purple,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 15),
          optionDropdown(
            label: 'Song Language',
            value: language,
            options: ['Nepali', 'Hindi', 'English'],
            onChanged: (v) {
              if (v != null) setState(() => language = v);
            },
          ),
          optionDropdown(
            label: 'Music Genre',
            value: musicStyle,
            options: [
              'Pop',
              'Rock',
              'Rap',
              'Hip-Hop',
              'Folk',
              'Lok Geet',
              'Modern Folk',
              'Classical',
              'Devotional',
              'Bhajan',
              'Romantic',
              'Sad',
              'Motivational',
              'Dance',
              'EDM',
              'Acoustic',
              'Cinematic',
              'Children Songs',
              'Instrumental',
            ],
            onChanged: (v) {
              if (v != null) setState(() => musicStyle = v);
            },
          ),
          optionDropdown(
            label: 'Song Mood',
            value: musicMood,
            options: [
              'Happy',
              'Romantic',
              'Emotional',
              'Sad',
              'Motivational',
              'Peaceful',
              'Energetic',
              'Devotional',
            ],
            onChanged: (v) {
              if (v != null) setState(() => musicMood = v);
            },
          ),
          optionDropdown(
            label: 'Vocal Style',
            value: vocalStyle,
            options: [
              'Male',
              'Female',
              'Male and Female',
              'Children',
              'Instrumental Only',
            ],
            onChanged: (v) {
              if (v != null) setState(() => vocalStyle = v);
            },
          ),
          TextField(
            controller: extraController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Extra music requirements',
              hintText: 'Example: Madal, flute, guitar, piano...',
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'VIDEO SETTINGS',
          style: TextStyle(
            color: aqua,
            fontWeight: FontWeight.bold,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 15),
        optionDropdown(
          label: 'Video Language',
          value: language,
          options: ['Nepali', 'Hindi', 'English'],
          onChanged: (v) {
            if (v != null) setState(() => language = v);
          },
        ),
        optionDropdown(
          label: 'Video Style',
          value: videoStyle,
          options: [
            '3D Cartoon Animation',
            '2D Cartoon Animation',
            'Realistic Cinematic',
            'Anime',
            'Documentary',
            'Short Film',
            'Educational',
            'Comedy',
            'Action',
            'Fantasy',
          ],
          onChanged: (v) {
            if (v != null) setState(() => videoStyle = v);
          },
        ),
        optionDropdown(
          label: 'Video Duration',
          value: videoDuration,
          options: [
            '30 seconds',
            '1 minute',
            '3 minutes',
            '5 minutes',
            '10 minutes',
          ],
          onChanged: (v) {
            if (v != null) setState(() => videoDuration = v);
          },
        ),
        optionDropdown(
          label: 'Aspect Ratio',
          value: aspectRatio,
          options: ['16:9', '9:16', '1:1'],
          onChanged: (v) {
            if (v != null) setState(() => aspectRatio = v);
          },
        ),
        TextField(
          controller: extraController,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Extra video requirements',
            hintText: 'Example: Two characters, village, camera...',
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // APPLICATION AI INSTRUCTION
  // ==========================================================

  String applicationInstruction(String prompt) {
    return '''
You are Across AI Application Creator.

Act as an expert Flutter developer,
Android application architect and UI/UX designer.

Answer in the same language as the user's main request.
Keep code, filenames, package names and programming terms
in their correct technical form.

TARGET PLATFORM: $appPlatform
DEVELOPMENT LEVEL: $appComplexity

USER IDEA:
$prompt

EXTRA REQUIREMENTS:
${extraController.text.trim().isEmpty ? 'No extra requirements.' : extraController.text.trim()}

Create a complete practical application development package.

1. APP IDENTITY
- App name
- Purpose
- Target users
- Main problem solved

2. FEATURES
- Complete feature list
- User roles
- Admin features
- Security requirements

3. UI/UX DESIGN
- Screen-by-screen design
- Colors and typography
- Buttons and navigation
- Responsive layout

4. USER FLOW
- First launch
- Registration and login
- Main dashboard
- Main features
- Logout and account management

5. FIREBASE ARCHITECTURE
- Authentication
- Firestore collections
- Document fields
- Storage requirements
- Security rules recommendations

6. FLUTTER PROJECT STRUCTURE
Show folders and filenames.

7. DEPENDENCIES
Give package names and compatible version guidance.
Do not invent package APIs.

8. COMPLETE FLUTTER CODE
Give code file by file.
Clearly label each filename.
Avoid incomplete placeholders.
If too large, divide into numbered parts.

9. TESTING
Give practical test steps.

10. APK BUILD
Explain how to build Android APK using GitHub Actions.

Never claim an APK has already been created.
Clearly identify code that needs verification.
Prioritize secure, maintainable working code.
''';
  }

  // ==========================================================
  // MUSIC AI INSTRUCTION
  // ==========================================================

  String musicInstruction(String prompt) {
    return '''
You are Across AI Music Creator.

Create original music-writing and composition material.

SONG LANGUAGE: $language
GENRE: $musicStyle
MOOD: $musicMood
VOCAL STYLE: $vocalStyle

USER IDEA:
$prompt

EXTRA REQUIREMENTS:
${extraController.text.trim().isEmpty ? 'No extra requirements.' : extraController.text.trim()}

Create a detailed original song package.

1. SONG TITLE
Create a memorable suitable title.

2. SONG CONCEPT
Explain meaning, story and emotion.

3. MUSIC DETAILS
- Genre
- Subgenre
- Mood
- Suggested BPM
- Time signature
- Key suggestion
- Instruments

4. ORIGINAL LYRICS
Write original lyrics in $language.
Use verse, pre-chorus, chorus and bridge.
Keep language natural and meaningful.
Do not copy existing copyrighted lyrics.

5. MELODY AND COMPOSITION
Describe melody, rhythm, vocal delivery,
instrument arrangement and musical progression.

6. VOCAL DIRECTION
Describe voice tone, pronunciation, harmony,
backing vocals and emotional expression.

7. PRODUCTION PLAN
Give intro, verse, chorus, bridge and outro arrangements.
Explain recording, mixing and mastering suggestions.

8. AUDIO GENERATION PROMPT
Create a detailed prompt for a compatible
external music-generation tool.

9. FINAL SONG SUMMARY
Summarize the complete music identity.

Do not claim an MP3 or WAV file has been generated.
This service currently produces text-based music plans
and original lyrics.
''';
  }

  // ==========================================================
  // VIDEO AI INSTRUCTION
  // ==========================================================

  String videoInstruction(String prompt) {
    return '''
You are Across AI Video Creator.

Act as a professional screenwriter,
animation director and video production planner.

VIDEO LANGUAGE: $language
VIDEO STYLE: $videoStyle
DURATION: $videoDuration
ASPECT RATIO: $aspectRatio

USER VIDEO IDEA:
$prompt

EXTRA REQUIREMENTS:
${extraController.text.trim().isEmpty ? 'No extra requirements.' : extraController.text.trim()}

Create a complete video production package.

1. VIDEO TITLE
Create a strong memorable title.

2. STORY
Write an original story with a clear beginning,
middle and ending.

3. CHARACTERS
Describe every character:
appearance, clothes, personality, voice,
age range and movement style.

4. VISUAL CONTINUITY
Keep character appearance, clothes, colors,
body proportions and important objects consistent.

5. SCENE-BY-SCENE PLAN
For every scene include:
- Scene number
- Location and background
- Characters
- Actions
- Duration
- Camera angle
- Camera movement
- Lighting
- Sound effects

6. IMAGE PROMPTS
Give a detailed image-generation prompt
for every scene.

7. VIDEO PROMPTS
Give a separate motion/video-generation prompt
for every scene.

8. DIALOGUE
Write natural dialogue in $language.
Identify each speaker.

9. NARRATION
Include voice-over where useful.

10. SOUND AND MUSIC
Suggest background music and sound effects.

11. EDITING PLAN
Explain transitions, pacing, subtitles,
scene order and ending.

12. THUMBNAIL PROMPT
Give a suitable thumbnail-generation prompt.

Do not claim an MP4 has been rendered or attached.
This service currently generates written
video production plans and prompts.
''';
  }

  // ==========================================================
  // BUILD INSTRUCTION
  // ==========================================================

  String buildInstruction(String prompt) {
    switch (widget.serviceType) {
      case 'application':
        return applicationInstruction(prompt);
      case 'music':
        return musicInstruction(prompt);
      default:
        return videoInstruction(prompt);
    }
  }

  // ==========================================================
  // GENERATE AI + SAVE DATABASE
  // ==========================================================

  Future<void> generateAI() async {
    final prompt = promptController.text.trim();
    final user = auth.currentUser;

    if (prompt.isEmpty) {
      showMessage('Please write your idea first.');
      return;
    }

    if (prompt.length > 8000) {
      showMessage('Please keep your prompt under 8000 characters.');
      return;
    }

    if (user == null) {
      showMessage('Please login first.');
      return;
    }

    setState(() {
      generating = true;
      generatedResult = '';
    });

    DocumentReference<Map<String, dynamic>>? docRef;

    try {
      docRef = await AcrossDatabaseService.savePrompt(
        uid: user.uid,
        serviceType: widget.serviceType,
        serviceName: title,
        prompt: prompt,
      );

      final result = await AcrossAIService.generate(
        buildInstruction(prompt),
      );

      await AcrossDatabaseService.saveResult(
        reference: docRef,
        result: result,
      );

      if (!mounted) return;

      setState(() {
        generatedResult = result;
      });

      showMessage('Your creation is ready!');
    } catch (e) {
      if (docRef != null) {
        try {
          await AcrossDatabaseService.saveFailure(
            reference: docRef,
            error: e.toString(),
          );
        } catch (_) {}
      }

      showMessage('Generation error: $e');
    } finally {
      if (mounted) {
        setState(() => generating = false);
      }
    }
  }

  // ==========================================================
  // EXPORT RESULT
  // ==========================================================

  Future<void> exportCurrentResult() async {
    final fileName =
        'across_ai_${widget.serviceType}_${DateTime.now().millisecondsSinceEpoch}.txt';

    await exportTextFile(
      context,
      '$title\n\n$generatedResult',
      fileName,
    );
  }

  // ==========================================================
  // SERVICE PAGE UI
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontSize: 18),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Icon(
                serviceIcon,
                size: 65,
                color: serviceColor,
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 25),
            TextField(
              controller: promptController,
              maxLines: 5,
              maxLength: 8000,
              decoration: InputDecoration(
                hintText: hint,
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 20),
            buildServiceOptions(),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                onPressed: generating ? null : generateAI,
                icon: generating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome),
                label: Text(
                  generating ? 'AI is creating...' : 'Generate with AI',
                  style: const TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: serviceColor,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 25),
            if (generating)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(15),
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: aqua),
                      SizedBox(height: 12),
                      Text(
                        'Please wait while Across AI creates your result.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ),
            if (generatedResult.isNotEmpty) ...[
              const Divider(color: Colors.white24),
              const SizedBox(height: 15),
              const Text(
                'AI GENERATED RESULT',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: aqua,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: serviceColor.withOpacity(0.5),
                  ),
                ),
                child: SelectableText(
                  generatedResult,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: exportCurrentResult,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Export Result (.txt)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: aqua,
                    side: const BorderSide(color: aqua),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 25),
            const Text(
              'Your prompts and generated results are saved in your account.',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// CREATIONS HISTORY
// ============================================================

class CreationsPage extends StatelessWidget {
  const CreationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;

    if (user == null) {
      return const Center(child: Text('Please login first.'));
    }

    final creations = AcrossDatabaseService.userCreations(user.uid)
        .orderBy('createdAt', descending: true);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: creations.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Database error: ${snapshot.error}'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.folder_open, size: 55, color: aqua),
                SizedBox(height: 12),
                Text('No creations yet.'),
                Text(
                  'Your saved prompts will appear here.',
                  style: TextStyle(color: Colors.white54),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final document = docs[index];
            final data = document.data();

            final type = data['serviceType'] ?? '';

            final color = type == 'application'
                ? blue
                : type == 'music'
                    ? purple
                    : aqua;

            final status = data['status'] ?? 'unknown';
            final result = data['generatedResult'] ?? '';
            final prompt = data['prompt'] ?? '';

            final icon = type == 'application'
                ? Icons.phone_android
                : type == 'music'
                    ? Icons.music_note
                    : Icons.video_library;

            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 12),
              child: ExpansionTile(
                leading: Icon(icon, color: color),
                title: Text(data['serviceName'] ?? 'Creation'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prompt.toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Status: $status',
                      style: TextStyle(color: color),
                    ),
                  ],
                ),
                children: [
                  if (result.toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(result.toString()),
                    ),
                  if (result.toString().isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'AI result is not available yet.',
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
                  if (result.toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: OutlinedButton.icon(
                        onPressed: () {
                          exportTextFile(
                            context,
                            '${data['serviceName'] ?? 'Across AI'}\n\n'
                            'Prompt:\n$prompt\n\n'
                            'Result:\n$result',
                            'across_ai_saved_${document.id}.txt',
                          );
                        },
                        icon: const Icon(Icons.download_outlined),
                        label: const Text('Export Result (.txt)'),
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) {
                            return AlertDialog(
                              backgroundColor: cardColor,
                              title: const Text('Delete creation?'),
                              content: const Text(
                                'This saved creation will be deleted.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(
                                    dialogContext,
                                    false,
                                  ),
                                  child: const Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(
                                    dialogContext,
                                    true,
                                  ),
                                  child: const Text(
                                    'Delete',
                                    style: TextStyle(color: Colors.redAccent),
                                  ),
                                ),
                              ],
                            );
                          },
                        );

                        if (confirm == true) {
                          try {
                            await document.reference.delete();

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Creation deleted.'),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Delete failed: $e')),
                              );
                            }
                          }
                        }
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ============================================================
// PROFILE
// ============================================================

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.account_circle_outlined,
              size: 85,
              color: aqua,
            ),
            const SizedBox(height: 18),
            const Text(
              'Your Account',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              user?.email ?? 'No email',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 25),
            ElevatedButton.icon(
              onPressed: () async {
                await auth.signOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
