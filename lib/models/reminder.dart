class Reminder {
  final int id;
  final String title;
  final String description;
  final DateTime scheduledAt;

  const Reminder({
    required this.id,
    required this.title,
    required this.description,
    required this.scheduledAt,
  });

  bool get isPast => !scheduledAt.isAfter(DateTime.now());

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'scheduledAt': scheduledAt.toIso8601String(),
      };

  factory Reminder.fromJson(Map<String, dynamic> json) {
    return Reminder(
      id: json['id'] as int,
      title: json['title'] as String,
      description: json['description'] as String,
      scheduledAt: DateTime.parse(json['scheduledAt'] as String),
    );
  }
}
