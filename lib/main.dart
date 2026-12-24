import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart' hide Config;
import 'package:animations/animations.dart';
import 'package:iconify_flutter/iconify_flutter.dart';
import 'package:iconify_flutter/icons/material_symbols.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import 'config.dart';
import 'screens/dashboard_screen.dart';
import 'screens/drying_screen.dart';
import 'screens/panduan_screen.dart';
import 'screens/notification_screen.dart';
import 'screens/pengaturan_screen.dart';
import 'screens/history_screen.dart';
import 'screens/splashscreen.dart';
import 'screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Config.loadConfig();
  Intl.defaultLocale = 'id_ID';
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF1E3A8A),
      statusBarIconBrightness: Brightness.light,
    ));

    return MaterialApp(
      title: 'GrainDryer',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
      ],
      theme: ThemeData(
        primarySwatch: Colors.blue,
        textTheme: GoogleFonts.montserratTextTheme(),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: FadeThroughPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          },
        ),
      ),
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login':  (context) => const LoginScreen(),
        '/': (context) => const MainScreen(),
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  static const List<Widget> _screens = [
    DashboardScreen(),
    HistoryScreen(),
    PanduanScreen(),
    NotificationScreen(),
    PengaturanScreen(),
    DryingScreen(),
  ];

  void _onItemTapped(int index) {
    if (_selectedIndex == index) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<bool> _onWillPop() async {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return false;
    }

    if (_selectedIndex != 0) {
      setState(() {
        _selectedIndex = 0;
      });
      return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) {
    final double screenHeight = MediaQuery.of(context).size.height;
    final double navBarHeight = (screenHeight * 0.08).clamp(60.0, 85.0) + 8.0;
    final double iconSize = (screenHeight * 0.032).clamp(22.0, 28.0);
    final double fontSize = (screenHeight * 0.014).clamp(10.0, 12.0);

    return PopScope(
      canPop: false,
      onPopInvoked: (bool didPop) async {
        if (!didPop) {
          final bool shouldPop = await _onWillPop();
          if (shouldPop && context.mounted) {
            SystemNavigator.pop();
          }
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            PageTransitionSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, primaryAnimation, secondaryAnimation) {
                return FadeThroughTransition(
                  animation: primaryAnimation,
                  secondaryAnimation: secondaryAnimation,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  child: child,
                );
              },
              child: IndexedStack(
                index: _selectedIndex,
                children: _screens,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                  child: Container(
                    height: navBarHeight,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.5),
                      border: Border(
                        top: BorderSide(
                          color: Colors.white.withOpacity(0.3),
                          width: 0.5,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 15,
                          offset: const Offset(0, -5),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(
                          index: 0,
                          iconifyIcon: MaterialSymbols.home_outline_rounded,
                          activeIconifyIcon: MaterialSymbols.home_rounded,
                          label: 'Beranda',
                          iconSize: iconSize,
                          fontSize: fontSize,
                        ),
                        _buildNavItem(
                          index: 5,
                          iconifyIcon: MaterialSymbols
                              .local_fire_department_outline_rounded,
                          activeIconifyIcon:
                              MaterialSymbols.local_fire_department_rounded,
                          label: 'Pengeringan',
                          iconSize: iconSize,
                          fontSize: fontSize,
                        ),
                        _buildNavItem(
                          index: 1,
                          iconifyIcon: MaterialSymbols.history_rounded,
                          activeIconifyIcon: MaterialSymbols.history_rounded,
                          label: 'Riwayat',
                          iconSize: iconSize,
                          fontSize: fontSize,
                        ),
                        // _buildNavItem(
                        //   index: 2,
                        //   iconifyIcon: MaterialSymbols.check_circle_outline_rounded,
                        //   activeIconifyIcon: MaterialSymbols.check_circle_rounded,
                        //   label: 'Validasi',
                        //   iconSize: iconSize,
                        //   fontSize: fontSize,
                        // ),
                        _buildNavItem(
                          index: 3,
                          iconifyIcon:
                              MaterialSymbols.notifications_outline_rounded,
                          activeIconifyIcon:
                              MaterialSymbols.notifications_active_rounded,
                          label: 'Notifikasi',
                          iconSize: iconSize,
                          fontSize: fontSize,
                        ),
                        _buildNavItem(
                          index: 4,
                          iconifyIcon: MaterialSymbols.devices,
                          activeIconifyIcon: MaterialSymbols.devices_rounded,
                          label: 'Perangkat',
                          iconSize: iconSize,
                          fontSize: fontSize,
                        ),
                        // _buildNavItem(
                        //   index: 2,
                        //   iconifyIcon: MaterialSymbols.book_outline_rounded,
                        //   activeIconifyIcon: MaterialSymbols.book_rounded,
                        //   label: 'Panduan',
                        //   iconSize: iconSize,
                        //   fontSize: fontSize,
                        // ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required String iconifyIcon,
    required String activeIconifyIcon,
    required String label,
    required double iconSize,
    required double fontSize,
  }) {
    bool isActive = _selectedIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => _onItemTapped(index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Iconify(
                isActive ? activeIconifyIcon : iconifyIcon,
                size: iconSize,
                color: isActive
                    ? const Color(0xFF1E3A8A)
                    : const Color.fromARGB(255, 80, 80, 80),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: fontSize * 0.9,
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                    color: isActive
                        ? const Color(0xFF1E3A8A)
                        : const Color.fromARGB(255, 80, 80, 80),
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 3,
                width: isActive ? 25 : 0,
                decoration: BoxDecoration(
                  color:
                      isActive ? const Color(0xFF1E3A8A) : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
