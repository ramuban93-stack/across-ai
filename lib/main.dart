

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    runApp(const AcrossAI());
  } catch (error) {
    runApp(FirebaseErrorApp(error: error.toString()));
  }
}

const navy = Color(0xFF101B35);
const cardColor = Color(0xFF263653);
const blue = Color(0xFF1877F2);
const purple = Color(0xFF8657F5);
const aqua = Color(0xFF20C9B7);

final auth = FirebaseAuth.instance;
final db = FirebaseFirestore.instance;

class AcrossAI extends StatelessWidget {
  const AcrossAI({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Across AI',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: navy,
        colorScheme: const ColorScheme.dark(
          primary: blue,
          surface: cardColor,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class FirebaseErrorApp extends StatelessWidget {
  final String error;
  const FirebaseErrorApp({super.key, required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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

// AUTH GATE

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

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: navy,
      body: Center(
        child: CircularProgressIndicator(color: aqua),
      ),
    );
  }
}

// LOGIN AND REGISTER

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

  Future<void> submit() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.length < 6) {
      showMessage('Email राख्नुहोस् र Password कम्तीमा 6 अक्षरको हुनुपर्छ।');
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
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Icon(Icons.auto_awesome, size: 65, color: aqua),
              const SizedBox(height: 15),
              const Text(
                'Across AI',
                style: TextStyle(
                  fontSize: 32,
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
                  filled: true,
                  fillColor: cardColor,
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline),
                  filled: true,
                  fillColor: cardColor,
                ),
              ),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: loading ? null : submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blue,
                  ),
                  child: loading
                      ? const CircularProgressIndicator()
                      : Text(isRegister ? 'REGISTER' : 'LOGIN'),
                ),
              ),
              TextButton(
                onPressed: loading
                    ? null
                    : () => setState(() => isRegister = !isRegister),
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

// HOME DASHBOARD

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
        backgroundColor: navy,
        elevation: 0,
        title: const Text(
          'Across AI',
          style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() => selectedIndex = 2),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: pages[selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex,
        onTap: (index) => setState(() => selectedIndex = index),
        backgroundColor: const Color(0xFF172440),
        selectedItemColor: blue,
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
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
          ),
          const Text(
            'YOUR AI.',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: blue,
            ),
          ),
          Text(
            'Create something amazing today.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.65),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Explore AI Services',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Application Generator',
            description: 'Turn your ideas into Android applications.',
            icon: Icons.phone_android,
            color: blue,
            tag: 'CREATE APPS',
            onTap: () => openService(
              context,
              'AI Application Generator',
              'Describe your application idea.',
              blue,
              Icons.phone_android,
              'application',
            ),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Music Generator',
            description: 'Create original music from your imagination.',
            icon: Icons.music_note,
            color: purple,
            tag: 'CREATE MUSIC',
            onTap: () => openService(
              context,
              'AI Music Generator',
              'Describe the music you want to create.',
              purple,
              Icons.music_note,
              'music',
            ),
          ),
          const SizedBox(height: 16),
          ServiceCard(
            title: 'AI Video Generator',
            description: 'Transform your ideas into amazing videos.',
            icon: Icons.video_library,
            color: aqua,
            tag: 'CREATE VIDEOS',
            onTap: () => openService(
              context,
              'AI Video Generator',
              'Describe the video you want to create.',
              aqua,
              Icons.video_library,
              'video',
            ),
          ),
          const SizedBox(height: 28),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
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
          const SizedBox(height: 25),
        ],
      ),
    );
  }
}

// SERVICE CARD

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
          border: Border.all(color: color.withOpacity(0.45)),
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
              style: const TextStyle(fontSize: 13, color: Colors.white70),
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

// OPEN SERVICE

void openService(
  BuildContext context,
  String title,
  String hint,
  Color color,
  IconData icon,
  String serviceType,
) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ServiceDashboard(
        title: title,
        hint: hint,
        color: color,
        icon: icon,
        serviceType: serviceType,
      ),
    ),
  );
}

// SAVE PROMPT TO FIRESTORE

class ServiceDashboard extends StatefulWidget {
  final String title;
  final String hint;
  final Color color;
  final IconData icon;
  final String serviceType;

  const ServiceDashboard({
    super.key,
    required this.title,
    required this.hint,
    required this.color,
    required this.icon,
    required this.serviceType,
  });

  @override
  State<ServiceDashboard> createState() => _ServiceDashboardState();
}

class _ServiceDashboardState extends State<ServiceDashboard> {
  final promptController = TextEditingController();
  bool saving = false;

  @override
  void dispose() {
    promptController.dispose();
    super.dispose();
  }

  Future<void> savePrompt() async {
    final prompt = promptController.text.trim();
    final user = auth.currentUser;

    if (prompt.isEmpty) {
      showMessage('Please write your prompt first.');
      return;
    }

    if (user == null) {
      showMessage('Please login first.');
      return;
    }

    setState(() => saving = true);

    try {
      await db
          .collection('users')
          .doc(user.uid)
          .collection('creations')
          .add({
        'serviceType': widget.serviceType,
        'serviceName': widget.title,
        'prompt': prompt,
        'status': 'prompt_saved',
        'createdAt': FieldValue.serverTimestamp(),
      });

      promptController.clear();
      showMessage('Prompt saved successfully to your database!');
    } catch (e) {
      showMessage('Database error: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: navy,
        title: Text(widget.title, style: const TextStyle(fontSize: 18)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 25),
            Icon(widget.icon, size: 60, color: widget.color),
            const SizedBox(height: 20),
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            Text(widget.hint, style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 30),
            TextField(
              controller: promptController,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'Write your prompt here...',
                filled: true,
                fillColor: cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: saving ? null : savePrompt,
                icon: const Icon(Icons.cloud_upload_outlined),
                label: Text(saving ? 'Saving...' : 'Save Prompt'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.color,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Your prompt will be saved securely in your account. AI generation will be connected in the next stage.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

// CREATIONS HISTORY

class CreationsPage extends StatelessWidget {
  const CreationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;

    if (user == null) return const LoginPage();

    final creations = db
        .collection('users')
        .doc(user.uid)
        .collection('creations')
        .orderBy('createdAt', descending: true);

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: creations.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Database error: ${snapshot.error}'));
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
            final data = docs[index].data();
            final type = data['serviceType'] ?? '';
            final color = type == 'application'
                ? blue
                : type == 'music'
                    ? purple
                    : aqua;

            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                leading: Icon(
                  type == 'application'
                      ? Icons.phone_android
                      : type == 'music'
                          ? Icons.music_note
                          : Icons.video_library,
                  color: color,
                ),
                title: Text(data['serviceName'] ?? 'Creation'),
                subtitle: Text(
                  data['prompt'] ?? '',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () async {
                    await docs[index].reference.delete();
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// PROFILE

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
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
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
