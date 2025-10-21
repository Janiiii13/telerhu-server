// lib/main.dart
import 'package:flutter/material.dart';
import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'public_user.dart';
import 'user_dashboard.dart';
import 'doctor_dashboard.dart';
import 'package:firebase_database/firebase_database.dart';

// Optional: offline mode page (keep if you have the file)
import 'offline_mode.dart';

const String kDatabaseUrl =
    "https://telerhu-default-rtdb.asia-southeast1.firebasedatabase.app";

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    debugPrint('Firebase initialized successfully');
  } catch (e, st) {
    debugPrint('Firebase.initializeApp() failed: $e\n$st');
  }
  runApp(const SmartRHUApp());
}

class SmartRHUApp extends StatelessWidget {
  const SmartRHUApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SMART RHU',
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 2), () {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LoginPage()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2F8D46),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.local_hospital, color: Colors.white, size: 100),
            SizedBox(height: 30),
            Text(
              'TeleRHU',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Loading...',
              style: TextStyle(fontSize: 16, color: Colors.white70),
            ),
            SizedBox(height: 24),
            CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  final Color primaryGreen = const Color(0xFF2F8D46);
  final Color accentGreen = const Color(0xFF3EB560);
  final Color lightGreen = const Color(0xFFB2D8B2);

  void _showError(String message) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Login Error"),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              ),
            ],
          ),
    );
  }

  /// Attempt to find a user record by either:
  /// 1) DB key users/<input> OR
  /// 2) users where child 'username' == input
  /// Returns a tuple: (foundKey, Map<String,dynamic> userData) or (null, null) if not found.
  Future<MapEntry<String, Map<String, dynamic>>?> _getUserRecordForLogin(
    String input,
  ) async {
    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: kDatabaseUrl,
    );
    final usersRef = db.ref().child('users');

    // 1) Try direct key lookup
    try {
      final directRef = usersRef.child(input);
      final event = await directRef.once();
      if (event.snapshot.exists && event.snapshot.value != null) {
        final raw = event.snapshot.value;
        if (raw is Map) {
          return MapEntry(input, Map<String, dynamic>.from(raw));
        } else {
          // Unexpected shape but still return as string-mapped map
          return MapEntry(input, {"value": raw});
        }
      }
    } catch (e) {
      debugPrint('Direct lookup error: $e');
    }

    // 2) Try searching by 'username' child field (orderByChild + equalTo)
    try {
      final query = usersRef.orderByChild('username').equalTo(input);
      final qEvent = await query.once();
      final qSnap = qEvent.snapshot;
      if (qSnap.exists && qSnap.value != null) {
        final dynamic raw = qSnap.value;
        if (raw is Map) {
          // There may be multiple matches (unlikely) — take first
          final entry = raw.entries.first;
          final key = entry.key;
          final val = entry.value;
          if (val is Map) {
            return MapEntry(key.toString(), Map<String, dynamic>.from(val));
          } else {
            return MapEntry(key.toString(), {"value": val});
          }
        }
      }
    } catch (e) {
      debugPrint('Query lookup error: $e');
    }

    // Not found
    return null;
  }

  /// Robust login that safely reads the Realtime Database users node without requiring Firebase Auth.
  Future<void> _login() async {
    String username = _usernameController.text.trim();
    String password = _passwordController.text.trim();

    if (username.isEmpty || password.isEmpty) {
      _showError("Please enter valid credentials.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      debugPrint('Attempting login for user (input): $username');

      final result = await _getUserRecordForLogin(username);

      if (!mounted) return;

      if (result == null) {
        _showError("User not found.");
        return;
      }

      final foundKey = result.key;
      final userData = result.value;

      debugPrint('Found user record under key="$foundKey", data=$userData');

      final storedPassword = (userData['password'] ?? '').toString();
      final rawRole = (userData['role'] ?? '').toString();
      final fullname = (userData['fullname'] ?? username).toString();

      if (storedPassword != password) {
        _showError("Incorrect password.");
        return;
      }

      final roleLower = rawRole.toLowerCase();

      if (roleLower == 'user' || roleLower == 'patient') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => PublicUserDashboard(username: foundKey),
          ),
        );
      } else if (roleLower == 'rhu' ||
          roleLower == 'healthcenter' ||
          roleLower == 'facility') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => UserDashboard(username: foundKey),
          ),
        );
      } else if (roleLower == 'doctor' || roleLower == 'dr') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder:
                (context) =>
                    DoctorDashboard(username: foundKey, doctorName: fullname),
          ),
        );
      } else {
        _showError("Unknown role: '$rawRole'. Please contact admin.");
        debugPrint('Full userData: $userData');
      }
    } catch (e, st) {
      debugPrint('Login exception: $e\n$st');
      if (!mounted) return;
      _showError("Login failed: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightGreen,
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 15,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.local_hospital, size: 90, color: primaryGreen),
                const SizedBox(height: 16),
                Text(
                  'TeleRHU Login',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: primaryGreen,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 30),

                // Username
                TextField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: 'Username',
                    labelStyle: TextStyle(color: primaryGreen),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: accentGreen, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primaryGreen, width: 1.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: Icon(Icons.person, color: primaryGreen),
                  ),
                ),
                const SizedBox(height: 20),

                // Password
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    labelStyle: TextStyle(color: primaryGreen),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: accentGreen, width: 2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: primaryGreen, width: 1.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    prefixIcon: Icon(Icons.lock, color: primaryGreen),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: primaryGreen,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 30),

                // Login button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 5,
                    ),
                    child:
                        _isLoading
                            ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                            : const Text(
                              'Login',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                  ),
                ),
                const SizedBox(height: 20),

                // Create Account button
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const RegisterPage(),
                      ),
                    );
                  },
                  child: Text(
                    "Create New Account",
                    style: TextStyle(color: primaryGreen, fontSize: 16),
                  ),
                ),

                // Offline Mode button
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const OfflineModePage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.wifi_off, color: Colors.grey),
                  label: const Text(
                    "Offline Mode",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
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

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _fullnameController = TextEditingController();
  final TextEditingController _mobilenumberController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  // OTP controller (visible on page)
  final TextEditingController _otpController = TextEditingController();

  final Color primaryGreen = const Color(0xFF2F8D46);
  final Color lightGreen = const Color(0xFFB2D8B2);

  bool _isLoading = false;
  bool _otpSent = false;
  String? _verificationId;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  void _showError(String message) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Registration Error"),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              ),
            ],
          ),
    );
  }

  Future<void> _sendOtp() async {
    String mobilenumber = _mobilenumberController.text.trim();
    if (mobilenumber.isEmpty) {
      _showError("Please enter mobile number.");
      return;
    }

    String phone = _normalizePhoneNumber(mobilenumber);
    if (phone == "") {
      _showError(
        "Invalid mobile number format. Example: 09171234567 or +639171234567",
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          try {
            await _auth.signInWithCredential(credential);
            await _createUserRecordAfterVerification();
            await _auth.signOut();
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Phone automatically verified. Account created."),
              ),
            );
            Navigator.pop(context);
          } catch (e) {
            if (mounted) _showError("Auto verification failed: $e");
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (mounted) _showError("Phone verification failed: ${e.message}");
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          setState(() => _otpSent = true);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("OTP sent. Enter the code below.")),
            );
          }
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
        timeout: const Duration(seconds: 60),
      );
    } catch (e) {
      _showError("Failed to send OTP: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtpAndSignup() async {
    String username = _usernameController.text.trim();
    String password = _passwordController.text.trim();
    String fullname = _fullnameController.text.trim();
    String mobilenumber = _mobilenumberController.text.trim();
    String confirmPassword = _confirmPasswordController.text.trim();
    String code = _otpController.text.trim();

    if (username.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty ||
        fullname.isEmpty ||
        mobilenumber.isEmpty) {
      _showError("Please fill all fields.");
      return;
    }
    if (password != confirmPassword) {
      _showError("Passwords do not match.");
      return;
    }
    if (code.isEmpty || _verificationId == null) {
      _showError("Please enter the OTP code.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: code,
      );

      await _auth.signInWithCredential(credential);

      await _saveUserToDatabase(
        username: username,
        fullname: fullname,
        password: password,
        mobilenumber: mobilenumber,
      );

      await _auth.signOut();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Account created! Please login.")),
      );
      Navigator.pop(context);
    } catch (e) {
      _showError("OTP verification failed: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _otpSent = false;
          _otpController.clear();
        });
      }
    }
  }

  Future<void> _createUserRecordAfterVerification() async {
    String username = _usernameController.text.trim();
    String password = _passwordController.text.trim();
    String fullname = _fullnameController.text.trim();
    String mobilenumber = _mobilenumberController.text.trim();

    if (username.isEmpty ||
        password.isEmpty ||
        fullname.isEmpty ||
        mobilenumber.isEmpty) {
      return;
    }

    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: kDatabaseUrl,
    );
    final ref = db.ref().child("users").child(username);

    final DatabaseEvent event = await ref.once();
    if (event.snapshot.value != null) {
      if (mounted)
        _showError("Username already exists. Please choose another.");
      return;
    }

    // Also make sure username isn't already stored as 'username' under another key
    final query = db
        .ref()
        .child('users')
        .orderByChild('username')
        .equalTo(username);
    final qEvent = await query.once();
    if (qEvent.snapshot.exists && qEvent.snapshot.value != null) {
      if (mounted)
        _showError(
          "Username already exists under another account. Please choose another.",
        );
      return;
    }

    await ref.set({
      "username": username,
      "fullname": fullname,
      "password": password,
      "mobilenumber": mobilenumber,
      "role": "user",
    });
  }

  Future<void> _saveUserToDatabase({
    required String username,
    required String fullname,
    required String password,
    required String mobilenumber,
  }) async {
    final db = FirebaseDatabase.instanceFor(
      app: Firebase.app(),
      databaseURL: kDatabaseUrl,
    );
    final ref = db.ref().child("users").child(username);

    // Prevent collision with either key or username field
    final existingByKey = await ref.once();
    if (existingByKey.snapshot.value != null) {
      throw Exception("Username already taken.");
    }
    final query = db
        .ref()
        .child('users')
        .orderByChild('username')
        .equalTo(username);
    final qEvent = await query.once();
    if (qEvent.snapshot.exists && qEvent.snapshot.value != null) {
      throw Exception("Username already taken.");
    }

    final record = {
      "username": username,
      "fullname": fullname,
      "password": password,
      "mobilenumber": mobilenumber,
      "role": "user",
    };

    await ref.set(record);
    debugPrint('Saved new user: $username -> $record');
  }

  String _normalizePhoneNumber(String input) {
    String phone = input.trim();
    if (phone.startsWith('0') && phone.length == 11) {
      return '+63${phone.substring(1)}';
    } else if (phone.startsWith('+') && phone.length >= 10) {
      return phone;
    } else if (phone.startsWith('63') && phone.length >= 11) {
      return '+$phone';
    } else {
      return '';
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _fullnameController.dispose();
    _mobilenumberController.dispose();
    _confirmPasswordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightGreen,
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 15,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person_add, size: 90, color: primaryGreen),
                const SizedBox(height: 16),
                Text(
                  'Create Account',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: primaryGreen,
                  ),
                ),
                const SizedBox(height: 30),
                TextField(
                  controller: _usernameController,
                  decoration: InputDecoration(
                    labelText: 'Username',
                    prefixIcon: Icon(Icons.person, color: primaryGreen),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _fullnameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person, color: primaryGreen),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _mobilenumberController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Mobile Number (e.g. 09171234567)',
                    prefixIcon: Icon(Icons.phone, color: primaryGreen),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock, color: primaryGreen),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _confirmPasswordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Confirm Password',
                    prefixIcon: Icon(Icons.lock, color: primaryGreen),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (_otpSent) ...[
                  TextField(
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'OTP Code',
                      prefixIcon: Icon(Icons.message, color: primaryGreen),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed:
                        _isLoading
                            ? null
                            : _otpSent
                            ? _verifyOtpAndSignup
                            : () async {
                              String username = _usernameController.text.trim();
                              if (username.isEmpty) {
                                _showError(
                                  "Please enter username before sending OTP.",
                                );
                                return;
                              }
                              final db = FirebaseDatabase.instanceFor(
                                app: Firebase.app(),
                                databaseURL: kDatabaseUrl,
                              );
                              final ref = db
                                  .ref()
                                  .child("users")
                                  .child(username);
                              final event = await ref.once();
                              if (event.snapshot.value != null) {
                                _showError(
                                  "Username already exists. Please choose another.",
                                );
                                return;
                              }
                              final query = db
                                  .ref()
                                  .child('users')
                                  .orderByChild('username')
                                  .equalTo(username);
                              final qEvent = await query.once();
                              if (qEvent.snapshot.exists &&
                                  qEvent.snapshot.value != null) {
                                _showError(
                                  "Username already exists under another account. Please choose another.",
                                );
                                return;
                              }
                              await _sendOtp();
                            },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child:
                        _isLoading
                            ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                            : Text(
                              _otpSent ? "Verify & Sign Up" : "Send OTP",
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text(
                    "Back to Login",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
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
