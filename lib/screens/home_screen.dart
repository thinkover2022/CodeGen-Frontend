import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/pdf_provider.dart';
import '../screens/page_content_screen.dart';
import '../widgets/table_of_contents_list.dart';
import '../widgets/upload_section.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final errorMessage = ref.watch(errorMessageProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF 목차 추출기'),
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        border: Border.all(color: Colors.red.shade200),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              errorMessage,
                              style: TextStyle(color: Colors.red.shade700),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () {
                              ref.read(pdfProvider.notifier).clearError();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                  const UploadSection(),
                  const SizedBox(height: 24),
                  const Expanded(child: TableOfContentsList()),
                ],
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              flex: 5,
              child: _ContentViewer(),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContentViewer extends ConsumerWidget {
  const _ContentViewer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasContents = ref.watch(hasContentsProvider);
    final isLoading = ref.watch(isLoadingProvider);
    final selectedEntry = ref.watch(selectedEntryProvider);

    if (isLoading && !hasContents) {
      return const _ContentPlaceholder(
        icon: Icons.cloud_upload_outlined,
        title: 'PDF 업로드 중...',
        description: '파일 업로드가 완료되면 오른쪽 영역에 페이지가 표시됩니다.',
      );
    }

    if (!hasContents) {
      return const _ContentPlaceholder(
        icon: Icons.picture_as_pdf_outlined,
        title: 'PDF 파일을 업로드하세요',
        description: '왼쪽 상단에서 PDF 파일을 업로드하면 목차가 생성됩니다.',
      );
    }

    if (selectedEntry == null) {
      return const _ContentPlaceholder(
        icon: Icons.menu_book_outlined,
        title: '목차에서 항목을 선택하세요',
        description: '왼쪽 목록에서 페이지를 선택하면 이 영역에 내용이 표시됩니다.',
      );
    }

    return Card(
      elevation: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: PageContentView(
          key: ValueKey(selectedEntry.pageNumber),
          pageNumber: selectedEntry.pageNumber,
          title: selectedEntry.title,
          onClose: () => ref.read(pdfProvider.notifier).setSelectedEntry(null),
        ),
      ),
    );
  }
}

class _ContentPlaceholder extends StatelessWidget {
  const _ContentPlaceholder({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 64, color: Colors.blue.shade300),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
