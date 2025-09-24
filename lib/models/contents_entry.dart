/// A simple data model layer for Flutter **without** using `json_serializable`.
///
/// It now contains three classes:
/// * `ContentsEntry`  – one row inside a table‑of‑contents.
/// * `TableOfContentsResponse` – server response that wraps many `ContentsEntry`s.
///
/// Drop this file into your project; no code‑generation or build‑runner needed.
library;

// ---------------------------------------------------------------------------
// 1) Table‑of‑contents entry
// ---------------------------------------------------------------------------

class ContentsEntry {
  /// Chapter or section number, e.g. "1.2.3". Can be `null` for top‑level titles.
  final String? chapterNumber;

  /// Visible title text.
  final String title;

  /// Starting page number where the entry appears.
  final int pageNumber;

  /// Depth level inside the hierarchy (0 = top‑level, 1 = subsection …).
  final int level;

  /// Raw line text from the PDF / source document.
  final String lineText;

  ContentsEntry({
    this.chapterNumber,
    required this.title,
    required this.pageNumber,
    required this.level,
    required this.lineText,
  });

  // ------------------------- JSON helpers -------------------------

  factory ContentsEntry.fromJson(Map<String, dynamic> json) => ContentsEntry(
        chapterNumber: json['chapter_number'] as String?,
        title: json['title'] as String? ?? '',
        pageNumber: (json['page_number'] as num?)?.toInt() ?? 0,
        level: (json['level'] as num?)?.toInt() ?? 0,
        lineText: json['line_text'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'chapter_number': chapterNumber,
        'title': title,
        'page_number': pageNumber,
        'level': level,
        'line_text': lineText,
      };

  @override
  String toString() =>
      'ContentsEntry(chapterNumber: $chapterNumber, title: $title, page: $pageNumber, level: $level)';
}

// ---------------------------------------------------------------------------
// 2) FastAPI response wrapper – aligns with the Python `TableOfContentsResponse`
// ---------------------------------------------------------------------------

class TableOfContentsResponse {
  /// Whether the server request succeeded.
  final bool success;

  /// Human‑readable status / error message.
  final String message;

  /// File identifier returned by the backend.
  final String fileId;

  /// Total number of TOC entries found in the document.
  final int totalEntries;

  /// List of page numbers on which the table‑of‑contents itself appears.
  final List<int> contentsPages;

  /// Parsed list of TOC entries.
  final List<ContentsEntry> entries;

  TableOfContentsResponse({
    required this.success,
    required this.message,
    required this.fileId,
    required this.totalEntries,
    required this.contentsPages,
    required this.entries,
  });

  // ------------------------- JSON helpers -------------------------

  /// Manual `fromJson` to avoid `json_serializable`.
  factory TableOfContentsResponse.fromJson(Map<String, dynamic> json) => TableOfContentsResponse(
        success: json['success'] as bool? ?? false,
        message: json['message'] as String? ?? '',
        fileId: json['file_id'] as String? ?? '',
        totalEntries: (json['total_entries'] as num?)?.toInt() ?? 0,
        contentsPages: (json['contents_pages'] as List<dynamic>? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        entries: (json['entries'] as List<dynamic>? ?? [])
            .map((e) => ContentsEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// Serialise back to JSON.
  Map<String, dynamic> toJson() => {
        'success': success,
        'message': message,
        'file_id': fileId,
        'total_entries': totalEntries,
        'contents_pages': contentsPages,
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  @override
  String toString() =>
      'TableOfContentsResponse(success: $success, message: $message, fileId: $fileId, totalEntries: $totalEntries, pages: $contentsPages, entries: ${entries.length})';
}

