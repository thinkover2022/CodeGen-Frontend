import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contents_entry.dart';
import '../models/page_content.dart';
import '../services/api_service.dart';

/// Immutable snapshot of the PDF parsing state shared across the app.
///
/// It keeps track of the uploaded file metadata, table-of-contents details,
/// and the cache of analysed page payloads.
class PdfState {
  final bool isLoading;
  final String? errorMessage;
  final String? currentFileId;
  final String? currentFileName;
  final TableOfContentsResponse? tableOfContentsResponse;
  final int? currentPageNumber;
  final ContentsEntry? selectedEntry;
  final Map<int, PageContentAnalysisResponse> pageContentCache;

  const PdfState({
    this.isLoading = false,
    this.errorMessage,
    this.currentFileId,
    this.currentFileName,
    this.tableOfContentsResponse,
    this.currentPageNumber,
    this.selectedEntry,
    this.pageContentCache = const {},
  });

  List<ContentsEntry> get contents => tableOfContentsResponse?.entries ?? [];
  bool get hasContents =>
      tableOfContentsResponse != null &&
      tableOfContentsResponse!.entries.isNotEmpty;

  /// Produces a new [PdfState] instance with selective overrides.
  ///
  /// When [clearError] is `true` the [errorMessage] field is nulled out even
  /// if [errorMessage] is omitted. [pageContentCache] can either be replaced or
  /// wiped by toggling [clearPageCache].
  PdfState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? currentFileId,
    String? currentFileName,
    TableOfContentsResponse? tableOfContentsResponse,
    int? currentPageNumber,
    ContentsEntry? selectedEntry,
    bool clearError = false,
    Map<int, PageContentAnalysisResponse>? pageContentCache,
    bool clearPageCache = false,
  }) {
    return PdfState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      currentFileId: currentFileId ?? this.currentFileId,
      currentFileName: currentFileName ?? this.currentFileName,
      tableOfContentsResponse:
          tableOfContentsResponse ?? this.tableOfContentsResponse,
      currentPageNumber: currentPageNumber ?? this.currentPageNumber,
      selectedEntry: selectedEntry ?? this.selectedEntry,
      pageContentCache:
          clearPageCache ? {} : (pageContentCache ?? this.pageContentCache),
    );
  }
}

/// Provides a shared [ApiService] instance.
final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});

/// Coordinates PDF uploads, table-of-contents retrieval and page analysis.
class PdfNotifier extends StateNotifier<PdfState> {
  final ApiService _apiService;

  PdfNotifier(this._apiService) : super(const PdfState());

  static const int _maxCachedPages = 10;

  /// Uploads [file] to the backend and refreshes the table of contents cache.
  ///
  /// Returns `true` when the upload/parse succeeds, otherwise stores the
  /// backend error message and returns `false`.
  Future<bool> uploadPdf(File file) async {
    state = state.copyWith(isLoading: true, clearError: true);

    try {
      final response = await _apiService.uploadPdf(file);

      if (response.success) {
        state = state.copyWith(
          isLoading: false,
          tableOfContentsResponse: response,
          currentFileName: file.path.split('/').last,
          currentFileId: response.fileId,
          selectedEntry: null,
          clearPageCache: true,
          currentPageNumber: null,
        );
        return true;
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: response.message,
        );
        return false;
      }
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      return false;
    }
  }

  /// Resets the entire PDF state (typically after a cleanup call).
  void clearData() {
    state = const PdfState();
  }

  /// Marks [entry] as selected and ensures its page has been analysed.
  /// Passing `null` clears the current selection and page.
  Future<void> setSelectedEntry(ContentsEntry? entry) async {
    state = state.copyWith(selectedEntry: entry);
    if (entry == null) {
      await _setCurrentPage(null);
      return;
    }

    await _setCurrentPage(entry.pageNumber);
  }

  /// Clears the latest error message from the state.
  void clearError() {
    state = state.copyWith(clearError: true);
  }

  // 파일 정리
  /// Invokes the backend cleanup endpoint and then resets the local state.
  Future<void> cleanup() async {
    if (state.currentFileId != null) {
      await _apiService.cleanupFile(state.currentFileId!);
    }
    clearData();
  }

  /// Returns cached page analysis or fetches it from the backend as needed.
  ///
  /// Throws if no file is currently loaded.
  Future<PageContentAnalysisResponse> ensurePageContent(int pageNumber) async {
    final cached = state.pageContentCache[pageNumber];
    if (cached != null) {
      return cached;
    }

    final fileId = state.currentFileId;
    if (fileId == null) {
      throw Exception('파일 ID가 없습니다.');
    }

    final response = await _apiService.analyzePageDetailedContent(
      pageNumber,
      fileId,
    );

    _storePageContent(response);
    return response;
  }

  /// Forces a fresh analysis for [pageNumber], replacing any cached result.
  Future<void> refreshPageContent(int pageNumber) async {
    final fileId = state.currentFileId;
    if (fileId == null) {
      throw Exception('파일 ID가 없습니다.');
    }

    final response = await _apiService.analyzePageDetailedContent(
      pageNumber,
      fileId,
    );
    _storePageContent(response, replaceExisting: true);
  }

  /// Adds [response] to the analysed-page cache, optionally replacing existing data.
  void _storePageContent(
    PageContentAnalysisResponse response, {
    bool replaceExisting = false,
  }) {
    final cache = Map<int, PageContentAnalysisResponse>.from(
      state.pageContentCache,
    );

    if (!replaceExisting && cache.containsKey(response.page)) {
      return;
    }

    cache[response.page] = response;

    if (cache.length > _maxCachedPages) {
      final firstKey = cache.keys.first;
      cache.remove(firstKey);
    }

    state = state.copyWith(pageContentCache: cache);
  }

  /// Prefetches the previous and next pages relative to [pageNumber].
  void _prefetchAround(int pageNumber) {
    unawaited(_prefetchPage(pageNumber - 1));
    unawaited(_prefetchPage(pageNumber + 1));
  }

  /// Loads [pageNumber] into the cache if it has not been analysed yet.
  Future<void> _prefetchPage(int pageNumber) async {
    if (pageNumber <= 0) {
      return;
    }

    if (state.pageContentCache.containsKey(pageNumber)) {
      return;
    }

    final fileId = state.currentFileId;
    if (fileId == null) {
      return;
    }

    try {
      final response = await _apiService.analyzePageDetailedContent(
        pageNumber,
        fileId,
      );
      _storePageContent(response);
    } catch (_) {
      // 사전 로드 실패는 무시
    }
  }

  /// Updates the state with [pageNumber] and ensures the analysis is cached.
  ///
  /// Passing `null` clears the current page information altogether.
  Future<void> _setCurrentPage(int? pageNumber) async {
    if (pageNumber == null) {
      state = state.copyWith(currentPageNumber: null);
      return;
    }

    if (pageNumber <= 0) {
      return;
    }

    try {
      await ensurePageContent(pageNumber);

      state = state.copyWith(currentPageNumber: pageNumber);
      _prefetchAround(pageNumber);
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
    }
  }

  /// Public helper to update the current page and prefetch neighbouring pages.
  Future<void> setCurrentPage(int pageNumber) async {
    await _setCurrentPage(pageNumber);
  }
}

// PDF 노티파이어 프로바이더
final pdfProvider = StateNotifierProvider<PdfNotifier, PdfState>((ref) {
  final apiService = ref.watch(apiServiceProvider);
  return PdfNotifier(apiService);
});

// 편의 프로바이더들
/// Convenience provider exposing the loading flag from [PdfState].
final isLoadingProvider = Provider<bool>((ref) {
  return ref.watch(pdfProvider).isLoading;
});

/// Convenience provider exposing the latest error message if any.
final errorMessageProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).errorMessage;
});

/// Convenience provider exposing the uploaded file name, if available.
final currentFileNameProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).currentFileName;
});

/// Convenience provider exposing the parsed table-of-contents entries.
final contentsProvider = Provider<List<ContentsEntry>>((ref) {
  return ref.watch(pdfProvider).contents;
});

/// Convenience provider indicating whether a table of contents is present.
final hasContentsProvider = Provider<bool>((ref) {
  return ref.watch(pdfProvider).hasContents;
});

/// Convenience provider exposing the currently selected TOC entry.
final selectedEntryProvider = Provider<ContentsEntry?>((ref) {
  return ref.watch(pdfProvider).selectedEntry;
});

/// Convenience provider exposing the backend file identifier.
final fileIdProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).currentFileId;
});

/// Convenience provider exposing the current page number, if any.
final currentPageNumberProvider = Provider<int?>((ref) {
  return ref.watch(pdfProvider).currentPageNumber;
});

/// Lazily loads page analysis while memoising results in [PdfNotifier].
final pageContentProvider = FutureProvider.autoDispose
    .family<PageContentAnalysisResponse, int>((ref, pageNumber) async {
  final notifier = ref.read(pdfProvider.notifier);
  return notifier.ensurePageContent(pageNumber);
});

final pageCacheKeysProvider = Provider<List<int>>((ref) {
  final cache = ref.watch(pdfProvider).pageContentCache;
  final keys = cache.keys.toList()..sort();
  return keys;
});
