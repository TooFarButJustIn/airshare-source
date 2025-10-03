import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/theme_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? Colors.black : const Color(0xFFF2F2F7),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 100,
            floating: false,
            pinned: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                'Settings',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              centerTitle: false,
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildSettingsSection(
                    context,
                    'Appearance',
                    [
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.moon,
                        title: 'Dark Mode',
                        trailing: Consumer<ThemeService>(
                          builder: (context, themeService, _) {
                            return CupertinoSwitch(
                              value: themeService.isDarkMode,
                              onChanged: (_) => themeService.toggleTheme(),
                              activeColor: const Color(0xFF007AFF),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildSettingsSection(
                    context,
                    'Network',
                    [
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.wifi,
                        title: 'WiFi Settings',
                        subtitle: 'Configure network preferences',
                        onTap: () => _showComingSoon(context),
                      ),
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.device_phone_portrait,
                        title: 'Device Name',
                        subtitle: 'Change how your device appears',
                        onTap: () => _showComingSoon(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildSettingsSection(
                    context,
                    'Storage',
                    [
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.folder,
                        title: 'Download Location',
                        subtitle: 'Choose where files are saved',
                        onTap: () => _showComingSoon(context),
                      ),
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.trash,
                        title: 'Clear Cache',
                        subtitle: 'Free up storage space',
                        onTap: () => _showComingSoon(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildSettingsSection(
                    context,
                    'About',
                    [
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.info,
                        title: 'App Version',
                        subtitle: '1.0.0',
                      ),
                      _buildSettingsTile(
                        context,
                        icon: CupertinoIcons.heart,
                        title: 'Rate App',
                        subtitle: 'Help us improve',
                        onTap: () => _showComingSoon(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsSection(BuildContext context, String title, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark 
                  ? Colors.white.withOpacity(0.6)
                  : Colors.black.withOpacity(0.6),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return ListTile(
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFF007AFF).withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 18,
          color: const Color(0xFF007AFF),
        ),
      ),
      title: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: isDark 
                    ? Colors.white.withOpacity(0.6)
                    : Colors.black.withOpacity(0.6),
              ),
            )
          : null,
      trailing: trailing ?? (onTap != null 
          ? Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: isDark 
                  ? Colors.white.withOpacity(0.3)
                  : Colors.black.withOpacity(0.3),
            )
          : null),
      onTap: onTap,
    );
  }

  void _showComingSoon(BuildContext context) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(
          'Coming Soon',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'This feature will be available in a future update.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          CupertinoDialogAction(
            child: Text(
              'OK',
              style: GoogleFonts.poppins(color: const Color(0xFF007AFF)),
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}
