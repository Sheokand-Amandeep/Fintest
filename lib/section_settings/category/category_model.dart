import 'package:fintracker/section_settings/type/type_model.dart';

/// Represents a financial category in the application (e.g., Groceries, Rent, Salary).
/// 
/// Categories are linked to a [TypeModel] which determines their financial behavior.
class CategoryModel {
  /// Unique identifier for the category in the database.
  int? id;

  /// Human-readable name of the category.
  String? name;

  /// Reference to the associated transaction type ID.
  int? typeId;

  /// The fully populated [TypeModel] object, often loaded via a JOIN operation.
  TypeModel? type;

  /// Additional notes or details about the category.
  String? description;

  /// Whether the category is currently active and selectable in the UI.
  bool? isActive;

  /// The timestamp when the category was first created.
  DateTime? createdAt;

  /// The timestamp when the category was last modified.
  DateTime? updatedAt;

  CategoryModel({
    this.id,
    this.name,
    this.typeId,
    this.type,
    this.description,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  /// Converts the [CategoryModel] instance into a [Map] for database storage.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'typeId': typeId ?? type?.id,

      'description': description,
      'isActive': isActive == true ? 1 : 0,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Creates a [CategoryModel] instance from a database [Map].
  /// 
  /// Also handles nested [TypeModel] data if it's present in the map (e.g., from a JOIN query).
  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      id: map['id'],
      name: map['name'],
      typeId: map['typeId'],
      type: map['behaviour'] != null ? TypeModel.fromMap(map) : null,
      description: map['description'],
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


