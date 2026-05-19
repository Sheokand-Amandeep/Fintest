/// Defines the accounting behaviour of a transaction type.
///
/// - [general]: Standard account (e.g., Cash, Bank). Positive balance means money is available.
/// - [creditor]: Income account. Positive balance means money received.
/// - [debtor]: Expense account. Positive balance means money spent (flipped sign in calculations).
enum TypeBehaviour { general, creditor, debtor }

/// Represents a classification for financial categories (e.g., Asset, Liability, Income, Expense).
class TypeModel {
  /// Unique identifier for the type in the database.
  int? id;

  /// Human-readable name of the type.
  String? name;

  /// The accounting behaviour associated with this type.
  TypeBehaviour? behaviour;

  /// Whether this type represents the user's own accounts (e.g., Bank, Wallet).
  bool? isMyAccount;

  /// Whether this type is currently active.
  bool? isActive;

  TypeModel({
    this.id,
    this.name,
    this.behaviour,
    this.isMyAccount,
    this.isActive = true,
  });

  /// Converts the [TypeModel] instance into a [Map] for database storage.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'behaviour': behaviour?.name,
      'isMyAccount': isMyAccount == true ? 1 : 0,
      'isActive': isActive == false ? 0 : 1,
    };
  }

  /// Creates a [TypeModel] instance from a database [Map].
  ///
  /// Handles potential field name aliases used in JOIN queries (e.g., 'typeTableId').
  factory TypeModel.fromMap(Map<String, dynamic> map) {
    return TypeModel(
      id: map['typeTableId'] ?? map['typeId'] ?? map['id'],
      name: map['behaviourName'] ?? map['name'],
      behaviour: map['behaviour'] != null
          ? TypeBehaviour.values.firstWhere(
              (e) =>
                  e.name.toLowerCase() ==
                  map['behaviour'].toString().toLowerCase(),
              orElse: () => TypeBehaviour.general,
            )
          : null,
      isMyAccount: map['isMyAccount'] == 1,
      isActive: map['isActive'] != 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TypeModel && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
