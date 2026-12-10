import '../../domain/entities/announcement.dart';

/// Model representasi data pengumuman (Data layer)
/// Menangani mapping ke/dari Map / JSON
class AnnouncementModel extends Announcement {
  const AnnouncementModel({
    required super.id,
    required super.title,
    required super.date,
    required super.category,
    required super.content,
    required super.author,
    super.imageUrl,
  });

  factory AnnouncementModel.fromMap(Map<String, dynamic> map) {
    return AnnouncementModel(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      date: map['date']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Umum',
      content: map['content']?.toString() ?? '',
      author: map['author']?.toString() ?? 'Admin Kampus',
      imageUrl: map['imageUrl']?.toString(),
    );
  }

  /// Alias JSON factory with null-safe string fallback (prevents type 'Null' errors).
  factory AnnouncementModel.fromJson(Map<String, dynamic> json) =>
      AnnouncementModel.fromMap(json);

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'date': date,
    'category': category,
    'content': content,
    'author': author,
    'imageUrl': imageUrl,
  };

  Announcement toEntity() => Announcement(
    id: id,
    title: title,
    date: date,
    category: category,
    content: content,
    author: author,
    imageUrl: imageUrl,
  );
}
