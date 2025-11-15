import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:background_fetch/background_fetch.dart'; // Keep this import for BackgroundFetch.configure and BackgroundFetch.finish
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// Import your other pages here
import 'home_page.dart';
import 'sign_up_page.dart';
import 'background_service.dart'; // Import the new background service file

// The main entry point of the application.
// This function initializes the app and runs the main widget.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  BackgroundFetch.registerHeadlessTask(backgroundFetchHeadlessTask);
  runApp(const SignInApp());
}

class SignInApp extends StatelessWidget {
  const SignInApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Egyptian Tourism',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: const Color(0xFF54786A),
        colorScheme: ColorScheme.fromSwatch().copyWith(
          primary: const Color(0xFF54786A),
          secondary: const Color(0xFFAA5725),
          surface: const Color(0xFFEFCF83),
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onSurface: const Color(0xFF624B1D),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F4E8),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF54786A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF54786A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFAA5725), width: 2),
          ),
          filled: true,
          fillColor: Colors.white,
          labelStyle: GoogleFonts.cairo(color: const Color(0xFF54786A)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFAA5725),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 32),
            textStyle: GoogleFonts.cairo(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
            elevation: 4,
            shadowColor: Colors.black.withOpacity(0.2),
          ),
        ),
        textTheme: GoogleFonts.cairoTextTheme(
          Theme.of(context).textTheme.apply(
                bodyColor: const Color(0xFF624B1D),
                displayColor: const Color(0xFF624B1D),
              ),
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: const Color(0xFF54786A),
          foregroundColor: const Color(0xFFEFCF83),
          elevation: 4,
          centerTitle: true,
          titleTextStyle: GoogleFonts.cairo(
            color: const Color(0xFFEFCF83),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
          iconTheme: const IconThemeData(color: Color(0xFFEFCF83)),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(16),
            ),
          ),
        ),
        // The fix for the `CardTheme` error.
        cardTheme: const CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
          color: Colors.white,
          margin: EdgeInsets.symmetric(vertical: 8),
        ),
      ),
      home: const SignInPage(),
    );
  }
}

class SignInPage extends StatefulWidget {
  const SignInPage({Key? key}) : super(key: key);

  @override
  _SignInPageState createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  String _email = '';
  String _password = '';
  late AnimationController _controller;
  late Animation<double> _logoAnimation;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _logoAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
    _initBackgroundFetch(); // Initialize BackgroundFetch
  }

  Future<void> _initBackgroundFetch() async {
    // Initialize flutter_local_notifications
    final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
        FlutterLocalNotificationsPlugin();

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings(
            'app_icon'); // Replace 'app_icon' with your app's notification icon name

    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
    );
    await flutterLocalNotificationsPlugin.initialize(initializationSettings);

    // Create a notification channel for Android 8.0+
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'background_fetch_channel', // Same ID as in background_service.dart
      'Background Fetch Notifications',
      description: 'Notifications from background fetch tasks',
      importance: Importance.max,
    );

    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    // Configure BackgroundFetch
    int status = await BackgroundFetch.configure(
        BackgroundFetchConfig(
          minimumFetchInterval: 15, // minutes
          stopOnTerminate: false,
          enableHeadless: true,
          requiresBatteryNotLow: false,
          requiresCharging: false,
          requiresStorageNotLow: false,
          requiresDeviceIdle: false,
          requiredNetworkType: NetworkType.ANY,
        ), (String taskId) async {
      // This is the UI-isolate callback for BackgroundFetch.
      print("[BackgroundFetch] Event received: $taskId");
      // IMPORTANT: You must complete the event.
      // If you don't, your app will be terminated.
      BackgroundFetch.finish(taskId);
    }, (String taskId) async {
      // This callback is executed when a task timeout occurs.
      print("[BackgroundFetch] TASK TIMEOUT: $taskId");
      BackgroundFetch.finish(taskId);
    });
    print('[BackgroundFetch] configure status: $status');

    // If the status is BackgroundFetch.STATUS_AVAILABLE, you can schedule tasks.
    if (status == BackgroundFetch.STATUS_AVAILABLE) {
      // Schedule a one-off task (optional)
      // BackgroundFetch.scheduleTask(TaskConfig(
      //   taskId: "com.example.iot_fin.my_task",
      //   delay: 5000, // milliseconds
      //   periodic: false,
      //   forceAlarmManager: true,
      //   stopOnTerminate: false,
      //   enableHeadless: true,
      // ));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Handles the sign-in logic by making a POST request to the server.
  void _signIn() async {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();
      setState(() {
        _isLoading = true;
      });
      final url = Uri.parse(
          'https://server2-production-3173.up.railway.app/api/customers/signin');
      final body = jsonEncode({
        'email': _email,
        'password': _password,
      });
      try {
        final response = await http.post(
          url,
          headers: const {'Content-Type': 'application/json'},
          body: body,
        );
        final data = jsonDecode(response.body);
        if (response.statusCode == 200 && data['customer'] != null) {
          setState(() {
            _isLoading = false;
          });
          if (mounted) {
            // Navigation to the home page after successful sign-in
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const HomePage(),
              ),
            );
          }
        } else {
          setState(() {
            _isLoading = false;
          });
          String errorMsg =
              data['error'] ?? data['message'] ?? 'Sign in failed.';
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(errorMsg),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: const Color(0xFFAA5725),
              ),
            );
          }
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        String errorMsg = 'An error occurred. Please try again.';
        if (e is SocketException || e is http.ClientException) {
          errorMsg = 'Network error: Unable to connect to server.';
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMsg),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              backgroundColor: const Color(0xFFAA5725),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomPaint(
        painter: BackgroundPainter(animation: _logoAnimation),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ScaleTransition(
                  scale: _logoAnimation,
                  child: const Icon(
                    Icons.account_balance,
                    color: Color(0xFF54786A),
                    size: 80,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Welcome Back!',
                  style: GoogleFonts.cairo(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF54786A),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sign in to continue your journey',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    color: const Color(0xFF54786A),
                  ),
                ),
                const SizedBox(height: 40),
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          TextFormField(
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              prefixIcon:
                                  Icon(Icons.email, color: Color(0xFF54786A)),
                              labelStyle: TextStyle(color: Color(0xFF54786A)),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) => value!.isEmpty
                                ? 'Please enter your email'
                                : null,
                            onSaved: (value) => _email = value!,
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            decoration: InputDecoration(
                              labelText: 'Password',
                              prefixIcon: const Icon(Icons.lock,
                                  color: Color(0xFF54786A)),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: const Color(0xFF54786A),
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscurePassword = !_obscurePassword;
                                  });
                                },
                              ),
                              labelStyle:
                                  const TextStyle(color: Color(0xFF54786A)),
                            ),
                            obscureText: _obscurePassword,
                            validator: (value) => value!.isEmpty
                                ? 'Please enter your password'
                                : null,
                            onSaved: (value) => _password = value!,
                          ),
                          const SizedBox(height: 32),
                          _isLoading
                              ? const CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFF54786A)),
                                )
                              : AnimatedScale(
                                  scale: 1.0,
                                  duration: const Duration(milliseconds: 200),
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF54786A),
                                      foregroundColor: const Color(0xFFEFCF83),
                                      minimumSize:
                                          const Size(double.infinity, 50),
                                    ),
                                    onPressed: _isLoading ? null : _signIn,
                                    child: const Text('Sign In'),
                                  ),
                                ),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: () {
                              // Placeholder for navigation to the sign-up page
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const SignUpPage()),
                              );
                            },
                            child: Text(
                              'Don\'t have an account? Sign Up',
                              style: GoogleFonts.cairo(
                                color: const Color(0xFF54786A),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BackgroundPainter extends CustomPainter {
  final Animation<double> animation;
  BackgroundPainter({required this.animation}) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    // Gradient background
    final gradient = LinearGradient(
      colors: [
        const Color(0xFFDED19D).withOpacity(0.8),
        const Color(0xFFF8F4E8),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      rect,
      Paint()..shader = gradient.createShader(rect),
    );

    // Floating elements
    final t = animation.value;
    final double w = size.width, h = size.height;

    // Draw hieroglyphic-inspired shapes
    final paint = Paint()
      ..color = const Color(0xFF54786A).withOpacity(0.1)
      ..style = PaintingStyle.fill;

    // Sun disk (like Ra)
    canvas.drawCircle(
      Offset(w * 0.8 + 30 * cos(t * 2 * pi), h * 0.2 + 20 * sin(t * 2 * pi)),
      40 + 5 * sin(t * 2 * pi),
      paint,
    );

    // Pyramid shape
    Path pyramid = Path();
    pyramid.moveTo(w * 0.2, h * 0.7);
    pyramid.lineTo(w * 0.4, h * 0.5);
    pyramid.lineTo(w * 0.6, h * 0.7);
    pyramid.close();
    canvas.drawPath(
        pyramid,
        paint
          ..color = const Color(0xFFAA5725).withOpacity(0.1)
          ..style = PaintingStyle.fill);

    // Nile river-like wave
    final wavePaint = Paint()
      ..color = const Color(0xFF54786A).withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    Path wave = Path();
    wave.moveTo(0, h * 0.8);
    for (double i = 0; i < w; i += 20) {
      wave.quadraticBezierTo(
        i + 10,
        h * 0.8 + 30 * sin(t * 2 * pi + i / 100),
        i + 20,
        h * 0.8,
      );
    }
    canvas.drawPath(wave, wavePaint);
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter oldDelegate) => true;
}
