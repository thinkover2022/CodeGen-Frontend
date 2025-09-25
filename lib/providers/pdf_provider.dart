import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contents_entry.dart';
import '../models/page_content.dart';
import '../services/api_service.dart';

// PDF 상태 클래스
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

// API 서비스 프로바이더
final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});

// PDF 상태 노티파이어
class PdfNotifier extends StateNotifier<PdfState> {
  final ApiService _apiService;

  PdfNotifier(this._apiService) : super(const PdfState());

  static const int _maxCachedPages = 10;

  // PDF 파일 업로드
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

  // 데이터 초기화
  void clearData() {
    state = const PdfState();
  }

  Future<void> setSelectedEntry(ContentsEntry? entry) async {
    state = state.copyWith(selectedEntry: entry);
    if (entry == null) {
      await _setCurrentPage(null);
      return;
    }

    await _setCurrentPage(entry.pageNumber);
  }

  // 에러 초기화
  void clearError() {
    state = state.copyWith(clearError: true);
  }

  // 파일 정리
  Future<void> cleanup() async {
    if (state.currentFileId != null) {
      await _apiService.cleanupFile(state.currentFileId!);
    }
    clearData();
  }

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

  Future<void> goToNextEntry() async {
    final nextPage =
        (state.currentPageNumber ?? state.selectedEntry?.pageNumber);
    if (nextPage == null) {
      return;
    }

    await _setCurrentPage(nextPage + 1);
  }

  Future<void> goToPreviousEntry() async {
    final prevPage =
        (state.currentPageNumber ?? state.selectedEntry?.pageNumber);
    if (prevPage == null || prevPage <= 1) {
      return;
    }

    await _setCurrentPage(prevPage - 1);
  }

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

  void _prefetchAround(int pageNumber) {
    unawaited(_prefetchPage(pageNumber - 1));
    unawaited(_prefetchPage(pageNumber + 1));
  }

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
final isLoadingProvider = Provider<bool>((ref) {
  return ref.watch(pdfProvider).isLoading;
});

final errorMessageProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).errorMessage;
});

final currentFileNameProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).currentFileName;
});

final contentsProvider = Provider<List<ContentsEntry>>((ref) {
  return ref.watch(pdfProvider).contents;
});

final hasContentsProvider = Provider<bool>((ref) {
  return ref.watch(pdfProvider).hasContents;
});

final selectedEntryProvider = Provider<ContentsEntry?>((ref) {
  return ref.watch(pdfProvider).selectedEntry;
});

final fileIdProvider = Provider<String?>((ref) {
  return ref.watch(pdfProvider).currentFileId;
});

final currentPageNumberProvider = Provider<int?>((ref) {
  return ref.watch(pdfProvider).currentPageNumber;
});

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
