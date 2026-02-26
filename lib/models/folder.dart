class Folder {
  final int? id;
  final String name;
  final int? parentId;
  final String createdAt;
  final String lastModified;

  Folder({
    this.id,
    required this.name,
    this.parentId,
    required this.createdAt,
    required this.lastModified,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'parent_id': parentId,
      'created_at': createdAt,
      'last_modified': lastModified,
    };
  }

  factory Folder.fromMap(Map<String, dynamic> map) {
    return Folder(
      id: map['id']?.toInt(),
      name: map['name'] ?? '',
      parentId: map['parent_id']?.toInt(),
      createdAt: map['created_at'] ?? '',
      lastModified: map['last_modified'] ?? '',
    );
  }

  Folder copyWith({
    int? id,
    String? name,
    int? parentId,
    bool clearParent = false,
    String? createdAt,
    String? lastModified,
  }) {
    return Folder(
      id: id ?? this.id,
      name: name ?? this.name,
      parentId: clearParent ? null : (parentId ?? this.parentId),
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }
}
