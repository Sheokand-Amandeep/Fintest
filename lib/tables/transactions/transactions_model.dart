/// Represents a financial transaction between two categories.
/// 
/// A transaction moves an [amount] from [fromCategoryId] to [toCategoryId].
class TransactionModel {
  /// Unique identifier for the transaction in the database.
  int? id;

  /// The date and time when the transaction occurred.
  DateTime? date;

  /// ID of the category the money is moving from (source).
  int? fromCategoryId;

  /// The monetary value of the transaction.
  double? amount;

  /// ID of the category the money is moving to (destination).
  int? toCategoryId;

  /// Optional description or memo for the transaction.
  String? description;

  /// Whether the transaction is active or marked as deleted.
  bool? isActive;

  /// Timestamp when the transaction was recorded.
  DateTime? createdAt;

  /// Timestamp when the transaction was last edited.
  DateTime? updatedAt;

  TransactionModel({
    this.id,
    this.date,
    this.fromCategoryId,
    this.amount,
    this.toCategoryId,
    this.description,
    this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  /// Converts the [TransactionModel] instance into a [Map] for database storage.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date?.toIso8601String(),
      'fromCategoryId': fromCategoryId,
      'amount': amount,
      'toCategoryId': toCategoryId,
      'description': description,
      'isActive': isActive == true ? 1 : 0,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Creates a [TransactionModel] instance from a database [Map].
  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    return TransactionModel(
      id: map['id'],
      date: map['date'] != null ? DateTime.parse(map['date']) : null,
      fromCategoryId: map['fromCategoryId'],
      amount: map['amount']?.toDouble(),
      toCategoryId: map['toCategoryId'],
      description: map['description'],
      isActive: map['isActive'] == 1,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : null,
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'])
          : null,
    );
  }
}

