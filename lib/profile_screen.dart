import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileScreen extends StatefulWidget {
  final String userName;
  final VoidCallback onLogout;
  final VoidCallback onToggleTheme;
  final ThemeMode currentMode;

  const ProfileScreen({
    super.key,
    required this.userName,
    required this.onLogout,
    required this.onToggleTheme,
    required this.currentMode,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _notificationsEnabled = true;
  bool _syncEnabled = true;
  bool _isLoading = false;
  
  // Profile Data
  String? _displayName;
  int _focusLength = 25;
  int _breakLength = 5;

  @override
  void initState() {
    super.initState();
    _displayName = widget.userName;
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);
    try {
      final data = await Supabase.instance.client
          .from('user_profiles')
          .select()
          .eq('id', user.id)
          .single();
      
      if (mounted) {
        setState(() {
          _displayName = data['display_name'] ?? widget.userName;
          _focusLength = data['preferred_focus_length'] ?? 25;
          _breakLength = data['preferred_break_length'] ?? 5;
        });
      }
    } catch (e) {
      debugPrint('Profil yükleme hatası: $e');
      // Tablo henüz yoksa veya veri bulunamadıysa varsayılanlar kalır
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showEditNameDialog() {
    final controller = TextEditingController(text: _displayName);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İsim Düzenle'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Yeni isminiz'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          TextButton(
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                setState(() => _displayName = newName);
                _updateProfile({'display_name': newName});
              }
              Navigator.pop(context);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateProfile(Map<String, dynamic> updates) async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      await Supabase.instance.client
          .from('user_profiles')
          .update(updates)
          .eq('id', user.id);
      
      _showSimpleSnackBar(context, 'Ayarlar kaydedildi ✨');
    } catch (e) {
      _showSimpleSnackBar(context, 'Hata: Profil güncellenemedi');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          // Profile Avatar
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [colorScheme.primary, colorScheme.primary.withBlue(255).withRed(100)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.primary.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Center(
              child: Icon(LucideIcons.user, size: 50, color: Colors.white),
            ),
          ),
          const SizedBox(height: 24),
          GestureDetector(
            onTap: _showEditNameDialog,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  (_displayName ?? widget.userName).toUpperCase(),
                  style: GoogleFonts.outfit(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onBackground,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(LucideIcons.edit3, size: 16, color: colorScheme.primary.withOpacity(0.5)),
              ],
            ),
          ),
          Text(
            'Clarity Üyesi',
            style: TextStyle(
              color: colorScheme.onBackground.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 40),
          // Stats Row
          Row(
            children: [
              _buildCompactStat(colorScheme, '$_focusLength dk', 'Odak Modu', LucideIcons.timer),
              const SizedBox(width: 16),
              _buildCompactStat(colorScheme, '$_breakLength dk', 'Mola Modu', LucideIcons.coffee),
              const SizedBox(width: 16),
              _buildCompactStat(colorScheme, '85%', 'Verim', LucideIcons.trendingUp),
            ],
          ),
          const SizedBox(height: 40),
          
          // Navigation Headings
          _buildSectionHeader('UYGULAMA AYARLARI', colorScheme),
          
          _buildMenuItem(
            context,
            'Tema Modu',
            widget.currentMode == ThemeMode.dark ? 'Koyu Tema' : 'Açık Tema',
            widget.currentMode == ThemeMode.dark ? LucideIcons.moon : LucideIcons.sun,
            colorScheme,
            onTap: widget.onToggleTheme,
            trailing: Switch.adaptive(
              value: widget.currentMode == ThemeMode.dark,
              onChanged: (_) => widget.onToggleTheme(),
              activeColor: colorScheme.primary,
            ),
          ),
          _buildMenuItem(
            context,
            'Bildirimler',
            _notificationsEnabled ? 'Sistem bildirimleri açık' : 'Bildirimler kapalı',
            _notificationsEnabled ? LucideIcons.bell : LucideIcons.bellOff,
            colorScheme,
            onTap: () => setState(() => _notificationsEnabled = !_notificationsEnabled),
            trailing: Switch.adaptive(
              value: _notificationsEnabled,
              onChanged: (val) => setState(() => _notificationsEnabled = val),
              activeColor: colorScheme.primary,
            ),
          ),
          
          const SizedBox(height: 12),
          _buildSectionHeader('HESAP VE VERİ', colorScheme),

          _buildMenuItem(
            context,
            'Giriş ve Güvenlik',
            'Şifre ve güvenlik ayarları',
            LucideIcons.shieldCheck,
            colorScheme,
            onTap: () => _showSecuritySettings(context),
          ),
          _buildMenuItem(
            context,
            'Tercihler',
            'Zamanlayıcı ve kişiselleştirme',
            LucideIcons.settings,
            colorScheme,
            onTap: () => _showPreferencesDialog(context),
          ),
          
          const SizedBox(height: 24),
          _buildMenuItem(
            context,
            'Çıkış Yap',
            'Hesabınızdan güvenli çıkış yapın',
            LucideIcons.logOut,
            colorScheme,
            isDestructive: true,
            onTap: widget.onLogout,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 16),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
            color: colorScheme.onBackground.withOpacity(0.4),
          ),
        ),
      ),
    );
  }

  void _showPreferencesDialog(BuildContext context) {
    int tempFocus = _focusLength;
    int tempBreak = _breakLength;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tercihler', style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 32),
              _buildPreferenceSlider('Odaklanma Süresi', tempFocus, 5, 60, (val) {
                setModalState(() => tempFocus = val.toInt());
              }),
              const SizedBox(height: 24),
              _buildPreferenceSlider('Mola Süresi', tempBreak, 1, 15, (val) {
                setModalState(() => tempBreak = val.toInt());
              }),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _focusLength = tempFocus;
                      _breakLength = tempBreak;
                    });
                    _updateProfile({
                      'preferred_focus_length': tempFocus,
                      'preferred_break_length': tempBreak,
                    });
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferenceSlider(String label, int value, double min, double max, ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('$value dakika', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: min,
          max: max,
          divisions: (max - min).toInt(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  void _showSecuritySettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Giriş ve Güvenlik',
                  style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x),
                )
              ],
            ),
            const SizedBox(height: 32),
            _buildSecurityOption(
              context,
              'Şifreyi Değiştir',
              'En son 2 ay önce değiştirildi',
              LucideIcons.key,
              onTap: () => _showSimpleSnackBar(context, 'Şifre değiştirme sayfasına yönlendiriliyor...'),
            ),
            _buildSecurityOption(
              context,
              'İki Faktörlü Doğrulama (2FA)',
              'Hesabınızı daha güvenli hale getirin',
              LucideIcons.shieldAlert,
              trailing: Switch.adaptive(value: false, onChanged: (v) {}),
            ),
            _buildSecurityOption(
              context,
              'E-posta Adresini Güncelle',
              'mevcut: ${widget.userName.toLowerCase()}@example.com',
              LucideIcons.mail,
              onTap: () {},
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Kapat', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityOption(BuildContext context, String title, String subtitle, IconData icon, {VoidCallback? onTap, Widget? trailing}) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: colorScheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: colorScheme.onSurface.withOpacity(0.5))),
                ],
              ),
            ),
            trailing ?? Icon(LucideIcons.chevronRight, size: 18, color: colorScheme.onSurface.withOpacity(0.3)),
          ],
        ),
      ),
    );
  }

  void _showSimpleSnackBar(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.primary,
      )
    );
  }

  Widget _buildCompactStat(ColorScheme colorScheme, String value, String label, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: colorScheme.primary),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    ColorScheme colorScheme, {
    VoidCallback? onTap,
    Widget? trailing,
    bool isDestructive = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: (isDestructive ? Colors.red : colorScheme.primary).withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            icon,
            size: 22,
            color: isDestructive ? Colors.red : colorScheme.primary,
          ),
        ),
        title: Text(
          title,
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: isDestructive ? Colors.red : colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
        trailing: trailing ?? Icon(LucideIcons.chevronRight, size: 20, color: colorScheme.onSurface.withOpacity(0.3)),
      ),
    );
  }
}
