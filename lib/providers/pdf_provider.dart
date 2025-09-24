import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contents_entry.dart';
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

  const PdfState({
    this.isLoading = false,
    this.errorMessage,
    this.currentFileId,
    this.currentFileName,
    this.tableOfContentsResponse,
    this.currentPageNumber,
    this.selectedEntry,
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

  void setSelectedEntry(ContentsEntry? entry) {
    state = state.copyWith(selectedEntry: entry);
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
