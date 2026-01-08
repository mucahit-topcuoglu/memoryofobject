import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'screens/home_screen.dart';
import 'screens/register_object_screen.dart';
import 'screens/recognize_object_screen.dart';
import 'screens/live_recognition_screen.dart';
import 'screens/camera_stream_screen.dart';
import 'screens/object_detail_screen.dart';
import 'screens/add_note_screen.dart';
import 'screens/upload_photo_screen.dart';
import 'screens/settings_screen.dart';
import 'services/api_service.dart';
import 'providers/object_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A0A0A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiService>(
          create: (_) => ApiService(),
        ),
        ChangeNotifierProvider<ObjectProvider>(
          create: (context) => ObjectProvider(
            context.read<ApiService>(),
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Nesnelerin Hafızası',
        debugShowCheckedModeBanner: false,
        theme: _buildDarkTheme(),
        darkTheme: _buildDarkTheme(),
        themeMode: ThemeMode.dark,
        initialRoute: '/',
        routes: {
          '/': (context) => const HomeScreen(),
          '/register': (context) => const RegisterObjectScreen(),
          '/recognize': (context) => const RecognizeObjectScreen(),
          '/live': (context) => const LiveRecognitionScreen(),
          '/camera-stream': (context) => const CameraStreamScreen(),
          '/upload-photo': (context) => const UploadPhotoScreen(),
          '/settings': (context) => const SettingsScreen(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/detail') {
            final objectId = settings.arguments as int;
            return MaterialPageRoute(
              builder: (context) => ObjectDetailScreen(objectId: objectId),
            );
          } else if (settings.name == '/add-note') {
            final objectId = settings.arguments as int;
            return MaterialPageRoute(
              builder: (context) => AddNoteScreen(objectId: objectId),
            );
          }
          return null;
        },
      ),
    );
  }

  static ThemeData _buildDarkTheme() {
    const cyberBlue = Color(0xFF00E5FF);
    const darkBg = Color(0xFF121212);
    const surfaceDark = Color(0xFF1A1A1A);
    const cardDark = Color(0xFF1E1E1E);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      colorScheme: const ColorScheme.dark(
        brightness: Brightness.dark,
        primary: cyberBlue,
        secondary: Color(0xFFD500F9),
        tertiary: Color(0xFF00BFA5),
        surface: surfaceDark,
        background: darkBg,
        error: Color(0xFFFF5252),
        onPrimary: Colors.black,
        onSecondary: Colors.black,
        onSurface: Colors.white,
        onBackground: Colors.white,
        surfaceVariant: cardDark,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: cyberBlue,
          letterSpacing: 1.5,
          shadows: [
            Shadow(
              color: cyberBlue,
              blurRadius: 12,
              offset: Offset(0, 0),
            ),
          ],
        ),
        iconTheme: const IconThemeData(
          color: cyberBlue,
          size: 24,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardDark.withOpacity(0.6),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: cyberBlue.withOpacity(0.2),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        shadowColor: cyberBlue.withOpacity(0.3),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cyberBlue.withOpacity(0.1),
        labelStyle: const TextStyle(
          color: cyberBlue,
          fontWeight: FontWeight.w600,
          fontSize: 12,
          letterSpacing: 0.5,
        ),
        side: BorderSide(
          color: cyberBlue.withOpacity(0.3),
          width: 1,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: cyberBlue,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(
            horizontal: 32,
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 8,
        backgroundColor: cyberBlue,
        foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cyberBlue.withOpacity(0.3),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: cyberBlue.withOpacity(0.2),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: cyberBlue,
            width: 2,
          ),
        ),
        labelStyle: const TextStyle(
          color: Colors.white70,
          fontSize: 14,
        ),
        hintStyle: TextStyle(
          color: Colors.white.withOpacity(0.3),
          fontSize: 14,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 16,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: cardDark,
        selectedItemColor: cyberBlue,
        unselectedItemColor: Colors.white38,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w400,
          fontSize: 11,
        ),
      ),
      iconTheme: const IconThemeData(
        color: cyberBlue,
        size: 24,
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withOpacity(0.1),
        thickness: 1,
        space: 1,
      ),
    );
  }
}
