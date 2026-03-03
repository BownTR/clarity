import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';

class PomodoroTimer extends StatefulWidget {
  final String taskTitle;
  final VoidCallback onClose;
  final int? initialFocusMinutes;
  final int? initialBreakMinutes;

  const PomodoroTimer({
    super.key,
    required this.taskTitle,
    required this.onClose,
    this.initialFocusMinutes,
    this.initialBreakMinutes,
  });

  @override
  State<PomodoroTimer> createState() => _PomodoroTimerState();
}

class _PomodoroTimerState extends State<PomodoroTimer> with TickerProviderStateMixin {
  static const _channel = MethodChannel('com.example.clarity/dnd');

  // Timer Settings
  int focusMinutes = 25;
  int breakMinutes = 5;
  
  // Timer State
  Timer? _timer;
  late int _focusRemaining;
  late int _breakRemaining;
  bool _isRunning = false;
  bool _isFocusMode = true;
  bool _deepFocusEnabled = false;

  int get _remainingSeconds => _isFocusMode ? _focusRemaining : _breakRemaining;
  set _remainingSeconds(int val) {
    if (_isFocusMode) {
      _focusRemaining = val;
    } else {
      _breakRemaining = val;
    }
  }

  @override
  void initState() {
    super.initState();
    focusMinutes = widget.initialFocusMinutes ?? 25;
    breakMinutes = widget.initialBreakMinutes ?? 5;
    _focusRemaining = focusMinutes * 60;
    _breakRemaining = breakMinutes * 60;
  }

  Future<void> _setDNDMode(bool on) async {
    try {
      if (on) {
        // 3 = INTERRUPTION_FILTER_NONE
        await _channel.invokeMethod('setInterruptionFilter', {'filter': 3});
      } else {
        // 1 = INTERRUPTION_FILTER_ALL
        await _channel.invokeMethod('setInterruptionFilter', {'filter': 1});
      }
    } on PlatformException catch (e) {
      debugPrint("DND Error: ${e.message}");
    }
  }

  Future<bool> _checkDNDAccess() async {
    try {
      return await _channel.invokeMethod('checkNotificationPolicyAccess') ?? false;
    } on PlatformException {
      return false;
    }
  }

  void _startTimer() async {
    if (_deepFocusEnabled && _isFocusMode) {
      bool hasAccess = await _checkDNDAccess();
      if (!hasAccess) {
        _showPermissionDialog();
        return;
      }
      await _setDNDMode(true);
    }

    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() {
          _remainingSeconds--;
        });
      } else {
        _timer?.cancel();
        _handleSessionComplete();
      }
    });
  }

  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(
          children: [
            const Icon(LucideIcons.shieldAlert, color: Color(0xFFEF4444)),
            const SizedBox(width: 12),
            Text('İzin Gerekiyor', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Derin Odak modunu aktif etmek için bildirim erişim izni vermeniz gerekmektedir. Ayarlara gidilsin mi?',
          style: GoogleFonts.outfit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hayır', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(context);
              await _channel.invokeMethod('gotoNotificationPolicySettings');
            },
            child: const Text('Evet, Git'),
          ),
        ],
      ),
    );
  }

  void _pauseTimer() async {
    _timer?.cancel();
    if (_deepFocusEnabled) {
      await _setDNDMode(false);
    }
    setState(() => _isRunning = false);
  }

  void _resetTimer() async {
    if (_isRunning) _timer?.cancel();
    if (_deepFocusEnabled) {
      await _setDNDMode(false);
    }
    setState(() {
      _isRunning = false;
      _focusRemaining = focusMinutes * 60;
      _breakRemaining = breakMinutes * 60;
    });
  }

  void _handleSessionComplete() async {
    if (_deepFocusEnabled) {
      await _setDNDMode(false);
    }
    setState(() {
      _isRunning = false;
      // Mevcut modu sıfırla ve diğerine geç
      if (_isFocusMode) {
        _focusRemaining = focusMinutes * 60;
      } else {
        _breakRemaining = breakMinutes * 60;
      }
      _isFocusMode = !_isFocusMode;
    });
    
    // Show Notification Dialog
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(_isFocusMode ? 'Mola Bitti!' : 'Odaklanma Bitti!'),
          content: Text(_isFocusMode 
            ? 'Tekrar çalışmaya hazır mısın?' 
            : 'Harika iş çıkardın! Şimdi kısa bir mola ver.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
    }
  }

  String _formatTime(int seconds) {
    int mins = seconds ~/ 60;
    int secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  double _getProgress() {
    int total = (_isFocusMode ? focusMinutes : breakMinutes) * 60;
    return 1 - (_remainingSeconds / total);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _setDNDMode(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final totalSeconds = (_isFocusMode ? focusMinutes : breakMinutes) * 60;
    final progress = 1 - (_remainingSeconds / totalSeconds);
    final accentColor = _isFocusMode ? colorScheme.primary : const Color(0xFF10B981);

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: widget.onClose,
                icon: const Icon(LucideIcons.x),
                style: IconButton.styleFrom(
                  backgroundColor: colorScheme.background,
                  padding: const EdgeInsets.all(12),
                ),
              ),
              Text(
                widget.taskTitle,
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              IconButton(
                onPressed: _showSettings,
                icon: const Icon(LucideIcons.settings),
                style: IconButton.styleFrom(
                  backgroundColor: colorScheme.background,
                  padding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 40),
          // Mode Indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_isFocusMode ? LucideIcons.brain : LucideIcons.coffee, size: 16, color: accentColor),
                const SizedBox(width: 8),
                Text(
                  _isFocusMode ? 'ODAKLANMA' : 'MOLA',
                  style: GoogleFonts.outfit(
                    color: accentColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 10,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),
          // Circular Progress and Timer
          Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 240,
                height: 240,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 500),
                  builder: (context, value, _) => CircularProgressIndicator(
                    value: value,
                    strokeWidth: 12,
                    backgroundColor: colorScheme.outlineVariant.withOpacity(0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                    strokeCap: StrokeCap.round,
                  ),
                ),
              ),
              // Inner Glow Effect
              Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [accentColor.withOpacity(0.15), Colors.transparent],
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _formatTime(_remainingSeconds),
                    style: GoogleFonts.outfit(
                      fontSize: 64,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -2,
                    ),
                  ),
                  if (_deepFocusEnabled && _isFocusMode)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.shield, size: 12, color: Colors.redAccent),
                          SizedBox(width: 4),
                          Text(
                            'DERİN ODAK',
                            style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.redAccent),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 48),
          // Control Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildControlButton(
                onPressed: _resetTimer,
                icon: LucideIcons.rotateCcw,
                color: colorScheme.onSurface.withOpacity(0.5),
              ),
              const SizedBox(width: 32),
              _buildMainButton(accentColor),
              const SizedBox(width: 32),
              _buildControlButton(
                onPressed: () {
                  if (_isRunning) _pauseTimer();
                  setState(() => _isFocusMode = !_isFocusMode);
                },
                icon: _isFocusMode ? LucideIcons.coffee : LucideIcons.brain,
                color: colorScheme.onSurface.withOpacity(0.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMainButton(Color color) {
    return GestureDetector(
      onTap: _isRunning ? _pauseTimer : _startTimer,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Icon(
          _isRunning ? LucideIcons.pause : LucideIcons.play,
          color: Colors.white,
          size: 36,
        ),
      ),
    );
  }

  Widget _buildControlButton({required VoidCallback onPressed, required IconData icon, required Color color}) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Icon(icon, size: 24, color: color),
      ),
    );
  }

  void _showSettings() {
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Zamanlayıcı Ayarları',
                style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              _buildSettingItem(
                'Odaklanma Süresi', 
                focusMinutes, 
                (val) => setModalState(() => focusMinutes = val)
              ),
              const SizedBox(height: 16),
              _buildSettingItem(
                'Mola Süresi', 
                breakMinutes, 
                (val) => setModalState(() => breakMinutes = val)
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 24),
              _buildSwitchItem(
                'Derin Odak Modu',
                'Bildirimleri ve dikkat dağıtıcıları engeller',
                _deepFocusEnabled,
                (val) => setModalState(() => _deepFocusEnabled = val),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _focusRemaining = focusMinutes * 60;
                      _breakRemaining = breakMinutes * 60;
                      _isRunning = false;
                      _timer?.cancel();
                    });
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.all(16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Kaydet ve Uygula', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingItem(String label, int value, Function(int) onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Row(
          children: [
            IconButton(
              onPressed: () => value > 1 ? onChanged(value - 1) : null,
              icon: const Icon(LucideIcons.minusCircle, size: 20),
            ),
            SizedBox(
              width: 40,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              onPressed: () => value < 60 ? onChanged(value + 1) : null,
              icon: const Icon(LucideIcons.plusCircle, size: 20),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSwitchItem(String title, String subtitle, bool value, Function(bool) onChanged) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          activeColor: Theme.of(context).colorScheme.primary,
          onChanged: (val) {
            setState(() => _deepFocusEnabled = val);
            onChanged(val);
          },
        ),
      ],
    );
  }
}
