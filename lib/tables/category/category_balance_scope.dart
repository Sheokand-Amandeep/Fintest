enum CategoryBalanceScopeType { allTime, upToDate, month }

class CategoryBalanceScope {
  final CategoryBalanceScopeType type;
  final DateTime? date;

  const CategoryBalanceScope._(this.type, this.date);

  const CategoryBalanceScope.allTime()
    : this._(CategoryBalanceScopeType.allTime, null);

  const CategoryBalanceScope.upToDate(DateTime date)
    : this._(CategoryBalanceScopeType.upToDate, date);

  const CategoryBalanceScope.month(DateTime month)
    : this._(CategoryBalanceScopeType.month, month);

  DateTime? get startDate {
    if (type != CategoryBalanceScopeType.month || date == null) return null;
    return DateTime(date!.year, date!.month, 1);
  }

  DateTime? get endDate {
    if (date == null) return null;
    if (type == CategoryBalanceScopeType.month) {
      return DateTime(date!.year, date!.month + 1, 0, 23, 59, 59);
    }
    if (type == CategoryBalanceScopeType.upToDate) {
      return DateTime(date!.year, date!.month, date!.day, 23, 59, 59);
    }
    return null;
  }

  String get label {
    if (date == null || type == CategoryBalanceScopeType.allTime) {
      return "All transactions";
    }

    const months = [
      "Jan",
      "Feb",
      "Mar",
      "Apr",
      "May",
      "Jun",
      "Jul",
      "Aug",
      "Sep",
      "Oct",
      "Nov",
      "Dec",
    ];

    if (type == CategoryBalanceScopeType.month) {
      return "${months[date!.month - 1]} ${date!.year}";
    }

    final day = date!.day.toString().padLeft(2, '0');
    return "Up to $day ${months[date!.month - 1]} ${date!.year}";
  }
}
