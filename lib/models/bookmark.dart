import 'dart:convert';

class Bookmark {
  final int? id;
  final String url;
  final String title;
  final String description;
  final String imageUrl;
  final int? folderId;
  final String createdAt;
  final String lastModified;
  final List<String> tags;

  Bookmark({
    this.id,
    required this.url,
    required this.title,
    required this.description,
    required this.imageUrl,
    this.folderId,
    required this.createdAt,
    required this.lastModified,
    this.tags = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'url': url,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'folder_id': folderId,
      'created_at': createdAt,
      'last_modified': lastModified,
      'tags': jsonEncode(tags),
    };
  }

  factory Bookmark.fromMap(Map<String, dynamic> map) {
    List<String> parsedTags = [];
    if (map['tags'] != null && map['tags'].toString().isNotEmpty) {
      try {
        parsedTags = List<String>.from(jsonDecode(map['tags']));
      } catch (e) {
        parsedTags = [];
      }
    }

    return Bookmark(
      id: map['id']?.toInt(),
      url: map['url'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      imageUrl: map['image_url'] ?? '',
      folderId: map['folder_id']?.toInt(),
      createdAt: map['created_at'] ?? '',
      lastModified: map['last_modified'] ?? '',
      tags: parsedTags,
    );
  }

  Bookmark copyWith({
    int? id,
    String? url,
    String? title,
    String? description,
    String? imageUrl,
    int? folderId,
    String? createdAt,
    String? lastModified,
    List<String>? tags,
  }) {
    return Bookmark(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      folderId: folderId ?? this.folderId,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
      tags: tags ?? this.tags,
    );
  }
}
