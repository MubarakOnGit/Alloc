class Category {
  final String id;
  final String? parentId;
  final String name;

  const Category({
    required this.id,
    this.parentId,
    required this.name,
  });
  
  bool get isSubcategory => parentId != null;
}
