enum TypeBehaviour { general, creditor, debtor }

class TypeModel {
  int? id;
  String? name;
  TypeBehaviour? behaviour;
  bool? isMyAccount;
  bool? showQR;
  bool? showUPI;
  bool? isActive;

  TypeModel({
    this.id,
    this.name,
    this.behaviour,
    this.isMyAccount,
    this.showQR,
    this.showUPI,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'behaviour': behaviour?.name,
      'isMyAccount': isMyAccount == true ? 1 : 0,
      'showQR': showQR == true ? 1 : 0,
      'showUPI': showUPI == true ? 1 : 0,
      'isActive': isActive == false ? 0 : 1,
    };
  }

  factory TypeModel.fromMap(Map<String, dynamic> map) {
    return TypeModel(
      id: map['typeTableId'] ?? map['typeId'] ?? map['id'],
      name: map['behaviourName'] ?? map['name'],
      behaviour: map['behaviour'] != null
          ? TypeBehaviour.values.firstWhere(
              (e) => e.name.toLowerCase() == map['behaviour'].toString().toLowerCase(),
              orElse: () => TypeBehaviour.general,
            )
          : null,
      isMyAccount: map['isMyAccount'] == 1,
      showQR: map['showQR'] == 1,
      showUPI: map['showUPI'] == 1,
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
