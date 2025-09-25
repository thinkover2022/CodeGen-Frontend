import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/pdf_provider.dart';

/// Uploads a PDF file and shows the current upload status.
class UploadSection extends ConsumerWidget {
  const UploadSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(isLoadingProvider);
    final currentFileName = ref.watch(currentFileNameProvider);
    final hasContents = ref.watch(hasContentsProvider);

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.upload_file, color: Colors.blue),
                SizedBox(width: 8),
                Text(
                  'PDF 파일 업로드',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 현재 파일 정보
            if (currentFileName != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  border: Border.all(color: Colors.green.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '업로드된 파일',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                            ),
                          ),
                          Text(
                            currentFileName,
                            style: TextStyle(color: Colors.green.shade600),
                          ),
                          if (hasContents)
                            Text(
                              '목차 추출 완료',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.green.shade600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 업로드 버튼
            ElevatedButton.icon(
              onPressed: isLoading ? null : () => _pickAndUploadFile(ref),
              icon: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.file_upload),
              label: Text(
                isLoading
                    ? '업로드 중...'
                    : currentFileName == null
                        ? 'PDF 파일 선택'
                        : '다른 파일 선택',
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: Colors.blue.shade600,
                foregroundColor: Colors.white,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'STM32 데이터시트 PDF 파일을 선택하세요',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// Prompts the user for a PDF file and hands it over to the [PdfNotifier].
  ///
  /// Clears the current selection after a successful upload so the user can
  /// pick a chapter from the refreshed table of contents.
  Future<void> _pickAndUploadFile(WidgetRef ref) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: false,
        withReadStream: false,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        final notifier = ref.read(pdfProvider.notifier);
        final success = await notifier.uploadPdf(file);
        if (success) {
          await notifier.setSelectedEntry(null);
        }
      }
    } catch (e) {
      // 에러는 provider에서 처리됨
      print('파일 선택 오류: $e');
    }
  }
}
