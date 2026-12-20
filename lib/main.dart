import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'screens/auth_gate.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const KuchniaApp());
}

class KuchniaApp extends StatelessWidget {
  const KuchniaApp({super.key});

  @override
  Widget build(BuildContext context) => const AuthGate();
}
