import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/splash_screen.dart';
import 'services/network_service.dart';
import 'services/file_service.dart';
import 'services/transfer_service.dart';
import 'services/permission_service.dart';
import 'services/theme_service.dart';
import 'services/room_service.dart';
import 'services/group_share_service.dart';
import 'services/received_files_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Request runtime permissions only where they apply
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    await PermissionService.requestPermissions();
  }
  runApp(const AirShareApp());
}

class AirShareApp extends StatelessWidget {
  const AirShareApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => NetworkService()),
        ChangeNotifierProvider(create: (_) => FileService()),
        ChangeNotifierProvider(create: (_) => ReceivedFilesService()),
        ChangeNotifierProxyProvider<ReceivedFilesService, TransferService>(
          create: (context) {
            final transferService = TransferService();
            transferService.setReceivedFilesService(context.read<ReceivedFilesService>());
            return transferService;
          },
          update: (context, receivedFilesService, transferService) {
            transferService?.setReceivedFilesService(receivedFilesService);
            return transferService ?? TransferService();
          },
        ),
        ChangeNotifierProvider(create: (_) => ThemeService()),
        ChangeNotifierProxyProvider<NetworkService, RoomService>(
          create: (context) => RoomService(context.read<NetworkService>()),
          update: (context, networkService, roomService) => 
              roomService ?? RoomService(networkService),
        ),
        ChangeNotifierProxyProvider2<TransferService, NetworkService, GroupShareService>(
          create: (context) => GroupShareService(
            context.read<TransferService>(),
            context.read<NetworkService>(),
          ),
          update: (context, transferService, networkService, groupShareService) => 
              groupShareService ?? GroupShareService(transferService, networkService),
        ),
      ],
      child: Consumer<ThemeService>(
        builder: (context, themeService, _) {
          return MaterialApp(
            title: 'AirShare',
            debugShowCheckedModeBanner: false,
            theme: _buildTheme(Brightness.light),
            darkTheme: _buildTheme(Brightness.dark),
            themeMode: themeService.themeMode,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF007AFF), // iOS blue
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: GoogleFonts.poppinsTextTheme(
        brightness == Brightness.light 
          ? ThemeData.light().textTheme 
          : ThemeData.dark().textTheme
      ),
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFF2F2F7) // iOS light background
          : const Color(0xFF000000), // iOS dark background
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: brightness == Brightness.light
            ? Colors.white
            : const Color(0xFF1C1C1E), // iOS dark card
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          backgroundColor: const Color(0xFF007AFF),
          foregroundColor: Colors.white,
        ),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: brightness == Brightness.light ? Colors.black : Colors.white,
        titleTextStyle: GoogleFonts.poppins(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: brightness == Brightness.light ? Colors.black : Colors.white,
        ),
      ),
    );
  }
}
