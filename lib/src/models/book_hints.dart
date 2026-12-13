import '../interfaces/book.dart';

/// Optional hints for the metadata lookup of an upload (or a review decision).
/// The server determines the real metadata itself.
class BookHints {
  final String? name;
  final String? series;

  /// Volume number, may be fractional (12.5).
  final num? number;
  final String? author;
  final String? isbn;

  /// Language code, e.g. de, en, ja.
  final String? language;
  final BookType? type;

  /// Pages as the client counts them, the base of the reading progress.
  final int? maxPage;

  BookHints({
    this.name,
    this.series,
    this.number,
    this.author,
    this.isbn,
    this.language,
    this.type,
    this.maxPage
  });

  Map<String, dynamic> toMap() {
    Map<String, dynamic> data = {
      'name': name,
      'series': series,
      'number': number,
      'author': author,
      'isbn': isbn,
      'language': language,
      'type': type?.value,
      'max_page': maxPage
    };
    data.removeWhere((key, value) => value == null || value == '');
    return data;
  }
}
