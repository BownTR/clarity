import 'package:flutter/material.dart';
import 'dart:math';

class TaskMetrics {
  final String title;
  final int completionTimeSeconds; // How long it usually takes
  final DateTime completedAt;
  final int priorityScore; // 1-3

  TaskMetrics({
    required this.title,
    required this.completionTimeSeconds,
    required this.completedAt,
    required this.priorityScore,
  });
}

class AiRecommendation {
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;

  AiRecommendation({
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
  });
}

class AiService {
  // Fake historical dataset for "Training"
  static final List<TaskMetrics> _history = [
    TaskMetrics(title: 'Kod İnceleme', completionTimeSeconds: 1500, completedAt: DateTime.now().subtract(const Duration(days: 1, hours: 2)), priorityScore: 2),
    TaskMetrics(title: 'E-posta Yanıtla', completionTimeSeconds: 600, completedAt: DateTime.now().subtract(const Duration(days: 1, hours: 4)), priorityScore: 1),
    TaskMetrics(title: 'Tasarım Revize', completionTimeSeconds: 3000, completedAt: DateTime.now().subtract(const Duration(days: 2, hours: 1)), priorityScore: 3),
    TaskMetrics(title: 'Dokümantasyon', completionTimeSeconds: 1800, completedAt: DateTime.now().subtract(const Duration(days: 2, hours: 3)), priorityScore: 2),
  ];

  static List<AiRecommendation> getRecommendations(List<dynamic> currentTasks) {
    List<AiRecommendation> recommendations = [];
    final now = DateTime.now();

    // Recommendation 1: Time-based suggestion
    if (now.hour < 11) {
      recommendations.add(AiRecommendation(
        title: 'Derin Odaklanma Zamanı',
        description: 'Zihniniz şu an en taze halinde. En zor görevlerinizi şimdi yapmanızı öneririm.',
        icon: Icons.psychology_outlined,
        accentColor: const Color(0xFF6366F1),
      ));
    } else if (now.hour >= 14 && now.hour <= 16) {
      recommendations.add(AiRecommendation(
        title: 'Enerji Düşüşü Tespit Edildi',
        description: 'Veriler bu saatlerde dikkatinizin dağıldığını gösteriyor. Kısa bir mola veya hafif görevler iyi gelebilir.',
        icon: Icons.battery_charging_full_outlined,
        accentColor: const Color(0xFFF59E0B),
      ));
    }

    // Recommendation 2: Task-load based suggestion (Eat the Frog)
    bool hasHighPriority = currentTasks.any((t) => t.priority.toString().contains('high'));
    if (hasHighPriority) {
      recommendations.add(AiRecommendation(
        title: 'Kurbağayı Ye!',
        description: 'Yüksek öncelikli görevlerinizi listenin başına aldık. Bunları bitirmek stresinizi %40 azaltacaktır.',
        icon: Icons.priority_high_outlined,
        accentColor: const Color(0xFFEF4444),
      ));
    }

    // Recommendation 3: Habit-based
    recommendations.add(AiRecommendation(
      title: 'İdeal Odak Seansı',
      description: 'Geçmiş verilerinize göre 45 dk odaklanma ve 10 dk mola sizin için en verimli döngü.',
      icon: Icons.timer_outlined,
      accentColor: const Color(0xFF10B981),
    ));

    return recommendations;
  }

  static String getDailyPushNotification() {
    final prompts = [
      "Bugün için 3 ana hedef belirledim. Hazır olduğunuzda başlayalım mı?",
      "Dünkü verimliliğiniz harikaydı! Bugün de aynı tempoyu koruyabiliriz.",
      "Günün ilk saatleri en yüksek odak kapasiteniz. Zor görevleri şimdi halledelim!",
    ];
    return prompts[Random().nextInt(prompts.length)];
  }
}
