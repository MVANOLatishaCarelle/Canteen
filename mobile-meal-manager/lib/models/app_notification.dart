enum NotificationKind {
  menuPublished,
  orderConfirmed,
  orderDelivered,
  orderCancelled,
  orderReminder,
  budgetAlert,
  deduction
}

class AppNotification {
  AppNotification(
      {required this.kind, required this.title, required this.body, this.at});

  final NotificationKind kind;
  final String title;
  final String body;
  final DateTime? at;
}
