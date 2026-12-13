import 'book_hints.dart';

/// Metadata of an upload. The server determines the real metadata itself and uses
/// [name], [volNumber], [author] and [language] only as hints for the lookup.
/// [maxPage] is the number of pages as the reader counts them, [releaseDate] is not sent. See [BookHints] for all hints.
class BookMeta {
  final String name;
  final int volNumber;
  final DateTime releaseDate;
  final String author;
  final String language;
  final int maxPage;

  BookMeta({
    required this.name,
    required this.volNumber,
    required this.releaseDate,
    required this.author,
    required this.language,
    required this.maxPage
  });

  BookHints toHints() => BookHints(
      name: name,
      number: volNumber,
      author: author,
      language: language,
      maxPage: maxPage > 0 ? maxPage : null
  );
}
