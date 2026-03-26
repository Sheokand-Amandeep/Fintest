import '../type/type_model.dart';

class CategoryModel {
  int? id;
  String? name;
  int? typeId;
  TypeModel? type; // Populated via join or separate query
  double? startvalue;
  String? description;
  String? upiId;
  bool? isActive;
  DateTime? createdAt;
  DateTime? updatedAt;

  CategoryModel({
    this.id,
    this.name,
    this.typeId,
    this.type,
    this.startvalue,
    this.description,
    this.upiId,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'typeId': typeId ?? type?.id,
      'type':
          type?.name, // Keeping for backward compatibility or simple debugging
      'startvalue': startvalue,
      'description': description,
      'upiId': upiId,
      'isActive': isActive == true ? 1 : 0,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'],
      name: map['name'],
      typeId: map['typeId'],
      type: map['behaviour'] != null ? TypeModel.fromMap(map) : null,
      startvalue: (map['startvalue'] as num?)?.toDouble() ?? 0.0,
      description: map['description'],
      upiId: map['upiId'],
      isActive: map['isActive'] != 0,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'])
          : null,
      updatedAt: map['updatedAt'] != null
          ? DateTime.parse(map['updatedAt'])
          : null,
    );
  }
}
