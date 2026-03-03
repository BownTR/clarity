import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'pomodoro_timer.dart';
import 'stats_screen.dart';
import 'auth_screen.dart';
import 'profile_screen.dart';
import 'ai_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Supabase.initialize(
    url: 'https://yfsttiiqtyujhvokokwt.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inlmc3R0aWlxdHl1amh2b2tva3d0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzI1NTA2MTIsImV4cCI6MjA4ODEyNjYxMn0.GmXL8gxch9oIpH5hNg4v2ZEBuZX1LaY_MAQm4kf4XUY',
  );

  runApp(const ClarityTasksApp());
}

enum TaskPriority { high, medium, low }

class Task {
  String id;
  String title;
  bool isCompleted;
  TaskPriority priority;

  Task({
    required this.id,
    required this.title,
    this.isCompleted = false,
    required this.priority,
  });
}

class ClarityTasksApp extends StatefulWidget {
  const ClarityTasksApp({super.key});

  @override
  State<ClarityTasksApp> createState() => _ClarityTasksAppState();
}

class _ClarityTasksAppState extends State<ClarityTasksApp> {
  ThemeMode _themeMode = ThemeMode.dark;
  String? _loggedInUserName;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  void _checkSession() {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      final user = session.user;
      final displayName = user.userMetadata?['username'] ?? user.email?.split('@').first ?? 'Kullanıcı';
      setState(() {
        _loggedInUserName = displayName;
      });
    }
  }

  void toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  void _handleLogin(String name) {
    setState(() {
      _loggedInUserName = name;
    });
  }

  void _handleLogout() async {
    await Supabase.instance.client.auth.signOut();
    setState(() {
      _loggedInUserName = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Clarity Görevler',
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1),
          background: const Color(0xFFF8FAFC),
          surface: Colors.white,
          onBackground: const Color(0xFF0F172A),
          onSurface: const Color(0xFF0F172A),
          primary: const Color(0xFF6366F1),
          outlineVariant: const Color(0xFFE2E8F0),
        ),
        textTheme: GoogleFonts.outfitTextTheme(),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF020617),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF818CF8),
          secondary: Color(0xFFC084FC),
          background: Color(0xFF020617),
          surface: Color(0xFF0F172A),
          onBackground: Color(0xFFF8FAFC),
          onSurface: Color(0xFFF8FAFC),
          outlineVariant: Color(0xFF1E293B),
        ),
        textTheme: GoogleFonts.outfitTextTheme(ThemeData.dark().textTheme),
      ),
      home: _loggedInUserName == null 
        ? AuthScreen(onLoginSuccess: _handleLogin)
        : TaskManagerScreen(
            onToggleTheme: toggleTheme, 
            currentMode: _themeMode,
            userName: _loggedInUserName!,
            onLogout: _handleLogout,
          ),
    );
  }
}

class TaskManagerScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final ThemeMode currentMode;
  final String userName;
  final VoidCallback onLogout;

  const TaskManagerScreen({
    super.key,
    required this.onToggleTheme,
    required this.currentMode,
    required this.userName,
    required this.onLogout,
  });

  @override
  State<TaskManagerScreen> createState() => _TaskManagerScreenState();
}

class _TaskManagerScreenState extends State<TaskManagerScreen> with SingleTickerProviderStateMixin {
  Task? _selectedTask;
  bool _showStats = false;
  int _currentIndex = 0;
  int? _expandedAiIndex;
  List<AiRecommendation> _aiTips = [];
  TaskPriority? _selectedPriorityFilter;
  
  // Profile Preferences
  int _userFocusMinutes = 25;
  int _userBreakMinutes = 5;

  @override
  void initState() {
    super.initState();
    _aiTips = AiService.getRecommendations(_tasks);
    _fetchUserPreferences();
    // Simulate smart push notification on startup
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showAiSmartNotification();
    });
  }

  Future<void> _fetchUserPreferences() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;

    try {
      final data = await Supabase.instance.client
          .from('user_profiles')
          .select('preferred_focus_length, preferred_break_length')
          .eq('id', user.id)
          .single();
      
      if (mounted) {
        setState(() {
          _userFocusMinutes = data['preferred_focus_length'] ?? 25;
          _userBreakMinutes = data['preferred_break_length'] ?? 5;
        });
      }
    } catch (e) {
      debugPrint('Tercihler yüklenemedi: $e');
    }
  }

  void _showAiSmartNotification() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        content: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10)],
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.sparkles, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('GÜNLÜK ÖNERİ', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                    Text(AiService.getDailyPushNotification(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  final List<Task> _tasks = [
    Task(id: '1', title: 'Tasarım Sistemi Güncellemesi', priority: TaskPriority.high),
    Task(id: '2', title: 'Kod İnceleme: Auth Katmanı', priority: TaskPriority.medium, isCompleted: true),
    Task(id: '3', title: 'Demo Videosu Hazırla', priority: TaskPriority.low),
  ];

  void _addTask(String title, TaskPriority priority) {
    setState(() {
      _tasks.insert(0, Task(
        id: DateTime.now().toString(),
        title: title,
        priority: priority,
      ));
    });
  }

  void _toggleTask(String id) {
    setState(() {
      final taskIndex = _tasks.indexWhere((t) => t.id == id);
      if (taskIndex != -1) {
        _tasks[taskIndex].isCompleted = !_tasks[taskIndex].isCompleted;
      }
    });
  }

  void _deleteTask(String id) {
    setState(() {
      _tasks.removeWhere((t) => t.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    int completedCount = _tasks.where((t) => t.isCompleted).length;
    double progress = _tasks.isEmpty ? 0 : completedCount / _tasks.length;

    final filteredTasks = _selectedPriorityFilter == null 
        ? _tasks 
        : _tasks.where((t) => t.priority == _selectedPriorityFilter).toList();

    return Scaffold(
      backgroundColor: colorScheme.background,
      body: SafeArea(
        child: IndexedStack(
          index: _currentIndex,
          children: [
            // Tab 0: Tasks View
            SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(colorScheme),
                  if (_selectedTask == null) ...[
                    _buildProgressCard(colorScheme, completedCount, progress),
                    _buildAiSuggestions(colorScheme),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'BUGÜNKÜ GÖREVLER',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                              color: colorScheme.onBackground.withOpacity(0.5),
                            ),
                          ),
                          Row(
                            children: [
                              if (_selectedPriorityFilter != null)
                                GestureDetector(
                                  onTap: () => setState(() => _selectedPriorityFilter = null),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Temizle',
                                          style: TextStyle(fontSize: 10, color: colorScheme.primary, fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(LucideIcons.x, size: 12, color: colorScheme.primary),
                                      ],
                                    ),
                                  ),
                                ),
                              _buildFilterMenu(colorScheme),
                            ],
                          ),
                        ],
                      ),
                    ),
                    filteredTasks.isEmpty
                        ? _buildEmptyState(colorScheme)
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            itemCount: filteredTasks.length,
                            itemBuilder: (context, index) {
                              return _buildTaskItem(filteredTasks[index], colorScheme);
                            },
                          ),
                   const SizedBox(height: 100),
                  ] else ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                      child: PomodoroTimer(
                        taskTitle: _selectedTask!.title,
                        onClose: () => setState(() => _selectedTask = null),
                        initialFocusMinutes: _userFocusMinutes,
                        initialBreakMinutes: _userBreakMinutes,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Tab 1: Dedicated Focus Timer
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: PomodoroTimer(
                  taskTitle: 'Genel Odaklanma',
                  onClose: () => setState(() => _currentIndex = 0),
                  initialFocusMinutes: _userFocusMinutes,
                  initialBreakMinutes: _userBreakMinutes,
                ),
              ),
            ),
            // Tab 2: Statistics View
            StatisticsScreen(onClose: () => setState(() => _currentIndex = 0)),
            // Tab 3: Profile View
            ProfileScreen(
              userName: widget.userName,
              onLogout: widget.onLogout,
              onToggleTheme: widget.onToggleTheme,
              currentMode: widget.currentMode,
            ),
          ],
        ),
      ),
      bottomNavigationBar: _selectedTask == null ? Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colorScheme.outlineVariant.withOpacity(0.5))),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          backgroundColor: colorScheme.background,
          elevation: 0,
          indicatorColor: colorScheme.primary.withOpacity(0.1),
          height: 65,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(LucideIcons.list, size: 20),
              selectedIcon: Icon(LucideIcons.list, color: Color(0xFF818CF8)),
              label: 'Görevler',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.timer, size: 20),
              selectedIcon: Icon(LucideIcons.timer, color: Color(0xFF818CF8)),
              label: 'Odaklan',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.barChart2, size: 20),
              selectedIcon: Icon(LucideIcons.barChart2, color: Color(0xFF818CF8)),
              label: 'İstatistik',
            ),
            NavigationDestination(
              icon: Icon(LucideIcons.user, size: 20),
              selectedIcon: Icon(LucideIcons.user, color: Color(0xFF818CF8)),
              label: 'Profil',
            ),
          ],
        ),
      ) : null,
     floatingActionButton: (_selectedTask == null && _currentIndex == 0) ? FloatingActionButton(
        onPressed: () => _showAddTaskModal(context),
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: const Icon(LucideIcons.plus, size: 28),
      ) : null,
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Merhaba, ${widget.userName}',
                style: GoogleFonts.outfit(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                  color: colorScheme.onBackground.withOpacity(0.4),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Günün Odak Noktası',
                style: GoogleFonts.outfit(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                  color: colorScheme.onBackground,
                ),
              ),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              color: colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
            ),
            child: IconButton(
              onPressed: widget.onToggleTheme,
              icon: Icon(
                widget.currentMode == ThemeMode.dark ? LucideIcons.sun : LucideIcons.moon,
                size: 20,
                color: colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressCard(ColorScheme colorScheme, int completed, double progress) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            colorScheme.primary,
            const Color(0xFF6366F1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withOpacity(0.3),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'İLERLEME',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6), 
                      fontWeight: FontWeight.w800, 
                      fontSize: 10,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '%${(progress * 100).toInt()} Hazır',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(LucideIcons.zap, color: Colors.white, size: 24),
              ),
            ],
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    height: 8,
                    width: constraints.maxWidth * progress,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: [
                        BoxShadow(color: Colors.white.withOpacity(0.3), blurRadius: 8),
                      ],
                    ),
                  ),
                ],
              );
            }
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_tasks.length} Görevden $completed tamamlandı',
                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11, fontWeight: FontWeight.w600),
              ),
              Icon(LucideIcons.trendingUp, color: Colors.white.withOpacity(0.7), size: 14),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskItem(Task task, ColorScheme colorScheme) {
    Color priorityColor;
    String priorityText;
    switch (task.priority) {
      case TaskPriority.high:
        priorityColor = const Color(0xFFEF4444);
        priorityText = 'YÜKSEK';
        break;
      case TaskPriority.medium:
        priorityColor = const Color(0xFFF59E0B);
        priorityText = 'ORTA';
        break;
      case TaskPriority.low:
        priorityColor = const Color(0xFF3B82F6);
        priorityText = 'DÜŞÜK';
        break;
      default:
        priorityColor = const Color(0xFF3B82F6);
        priorityText = 'DÜŞÜK';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colorScheme.outlineVariant.withOpacity(0.5),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => _toggleTask(task.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: task.isCompleted ? colorScheme.primary : Colors.transparent,
                border: Border.all(
                  color: task.isCompleted ? colorScheme.primary : colorScheme.onSurface.withOpacity(0.3),
                  width: 2,
                ),
              ),
              child: task.isCompleted
                  ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                  : null,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedTask = task),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: GoogleFonts.outfit(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: task.isCompleted ? colorScheme.onSurface.withOpacity(0.4) : colorScheme.onSurface,
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: priorityColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: priorityColor.withOpacity(0.3)),
                    ),
                    child: Text(
                      priorityText,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: priorityColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: () => _deleteTask(task.id),
            icon: Icon(LucideIcons.trash2, size: 20, color: colorScheme.error.withOpacity(0.7)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(LucideIcons.clipboardList, size: 60, color: colorScheme.onBackground.withOpacity(0.1)),
          const SizedBox(height: 16),
          Text(
            'Harika! Tüm görevler bitti.',
            style: TextStyle(color: colorScheme.onBackground.withOpacity(0.4), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  void _showAddTaskModal(BuildContext context) {
    String newTitle = '';
    TaskPriority selectedPriority = TaskPriority.medium;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 40,
            top: 32,
            left: 24,
            right: 24,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Yeni Görev',
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                autofocus: true,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Ne planlıyorsun?',
                  hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
                  border: UnderlineInputBorder(
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                  ),
                ),
                onChanged: (val) => newTitle = val,
              ),
              const SizedBox(height: 32),
              const Text(
                'ÖNCELİK',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2),
              ),
              const SizedBox(height: 12),
              Row(
                children: TaskPriority.values.map((p) {
                  bool isSelected = selectedPriority == p;
                  Color color;
                  String pLabel;
                  switch (p) {
                    case TaskPriority.high: 
                      color = const Color(0xFFEF4444); 
                      pLabel = 'YÜKSEK';
                      break;
                    case TaskPriority.medium: 
                      color = const Color(0xFFF59E0B); 
                      pLabel = 'ORTA';
                      break;
                    case TaskPriority.low: 
                      color = const Color(0xFF3B82F6); 
                      pLabel = 'DÜŞÜK';
                      break;
                  }
                  
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () => setModalState(() => selectedPriority = p),
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: isSelected ? color : color.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? color : color.withOpacity(0.2),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              pLabel,
                              style: TextStyle(
                                color: isSelected ? Colors.white : color,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () {
                    if (newTitle.trim().isNotEmpty) {
                      _addTask(newTitle, selectedPriority);
                      Navigator.pop(context);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 0,
                  ),
                  child: const Text('Görevi Oluştur', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterMenu(ColorScheme colorScheme) {
    return PopupMenuButton<TaskPriority?>(
      initialValue: _selectedPriorityFilter,
      onSelected: (priority) => setState(() => _selectedPriorityFilter = priority),
      icon: Icon(
        LucideIcons.filter, 
        size: 18, 
        color: _selectedPriorityFilter == null ? colorScheme.onBackground.withOpacity(0.5) : colorScheme.primary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: null,
          child: Text('Tümünü Göster'),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: TaskPriority.high,
          child: Row(
            children: [
              Icon(LucideIcons.circle, size: 12, color: Color(0xFFEF4444)),
              SizedBox(width: 8),
              Text('Yüksek'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: TaskPriority.medium,
          child: Row(
            children: [
              Icon(LucideIcons.circle, size: 12, color: Color(0xFFF59E0B)),
              SizedBox(width: 8),
              Text('Orta'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: TaskPriority.low,
          child: Row(
            children: [
              Icon(LucideIcons.circle, size: 12, color: Color(0xFF3B82F6)),
              SizedBox(width: 8),
              Text('Düşük'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiSuggestions(ColorScheme colorScheme) {
    if (_aiTips.isEmpty) return const SizedBox.shrink();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              Icon(LucideIcons.sparkles, size: 16, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'AI ÖNERİLERİ',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: colorScheme.onBackground.withOpacity(0.5),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 140,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: _aiTips.length,
            itemBuilder: (context, index) {
              final tip = _aiTips[index];
              bool isExpanded = _expandedAiIndex == index;
              
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _expandedAiIndex = isExpanded ? null : index;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  width: isExpanded ? 300 : 250,
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: tip.accentColor.withOpacity(isExpanded ? 0.6 : 0.2), width: isExpanded ? 2 : 1),
                    boxShadow: isExpanded ? [
                      BoxShadow(color: tip.accentColor.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
                    ] : null,
                  ),
                  child: Row(
                    crossAxisAlignment: isExpanded ? CrossAxisAlignment.start : CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: tip.accentColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(tip.icon, size: 20, color: tip.accentColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: isExpanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                          children: [
                            Text(
                              tip.title,
                              style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tip.description,
                              maxLines: isExpanded ? 5 : 2,
                              overflow: isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11, 
                                height: 1.4,
                                color: colorScheme.onSurface.withOpacity(isExpanded ? 0.9 : 0.6)
                              ),
                            ),
                            if (isExpanded) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Kapatmak için dokun',
                                style: TextStyle(fontSize: 8, color: tip.accentColor.withOpacity(0.5), fontStyle: FontStyle.italic),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
