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
    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF 목차 추출기'),
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final initialWidth = maxWidth * 0.35;
            return _ResizableSplitView(
              initialPrimaryWidth: initialWidth,
              primary: Consumer(builder: (context, ref, _) {
                return _Sidebar(errorMessage: ref.watch(errorMessageProvider));
              }),
              secondary: const _ContentViewer(),
            );
          },
        ),
      ),
    );
  }
}

class _ResizableSplitView extends StatefulWidget {
  const _ResizableSplitView({
    required this.primary,
    required this.secondary,
    required this.initialPrimaryWidth,
  });

  final Widget primary;
  final Widget secondary;
  final double initialPrimaryWidth;

  @override
  State<_ResizableSplitView> createState() => _ResizableSplitViewState();
}

class _ResizableSplitViewState extends State<_ResizableSplitView> {
  static const double _minPrimaryWidth = 240;
  static const double _minSecondaryWidth = 320;
  static const double _dividerWidth = 12;

  late double _primaryWidth;

  @override
  void initState() {
    super.initState();
    _primaryWidth = widget.initialPrimaryWidth;
  }

  @override
  void didUpdateWidget(covariant _ResizableSplitView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPrimaryWidth != widget.initialPrimaryWidth) {
      _primaryWidth = widget.initialPrimaryWidth;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final clampedPrimary = _primaryWidth.clamp(
          _minPrimaryWidth,
          (maxWidth - _minSecondaryWidth).clamp(_minPrimaryWidth, maxWidth),
        );

        if (clampedPrimary != _primaryWidth) {
          _primaryWidth = clampedPrimary.toDouble();
        }

        final secondaryWidth = (maxWidth - _dividerWidth - _primaryWidth)
            .clamp(_minSecondaryWidth, maxWidth);

        return Row(
          children: [
            SizedBox(
              width: _primaryWidth,
              child: widget.primary,
            ),
            _SplitHandle(
              onDrag: (delta) {
                setState(() {
                  _primaryWidth = (_primaryWidth + delta)
                      .clamp(_minPrimaryWidth, maxWidth - _minSecondaryWidth);
                });
              },
            ),
            SizedBox(
              width: secondaryWidth.toDouble(),
              child: widget.secondary,
            ),
          ],
        );
      },
    );
  }
}

class _SplitHandle extends StatelessWidget {
  const _SplitHandle({required this.onDrag});

  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        child: Container(
          width: _ResizableSplitViewState._dividerWidth,
          margin: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Center(
            child: Container(
              width: 2,
              height: double.infinity,
              color: Colors.grey.shade400,
            ),
          ),
        ),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.errorMessage});

  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const UploadSection(),
        if (errorMessage != null) ...[
          const SizedBox(height: 12),
          _ErrorBanner(message: errorMessage!),
        ],
        const SizedBox(height: 12),
        const Expanded(child: TableOfContentsList()),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade400),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: Colors.red.shade700),
            ),
          ),
        ],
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

class _ContentViewer extends ConsumerStatefulWidget {
  const _ContentViewer();

  @override
  ConsumerState<_ContentViewer> createState() => _ContentViewerState();
}

class _ContentViewerState extends ConsumerState<_ContentViewer> {
  PageController? _pageController;
  bool _listenerAttached = false;
  int _currentPageIndex = 0;
  bool _isInternalJump = false;

  @override
  Widget build(BuildContext context) {
    final hasContents = ref.watch(hasContentsProvider);
    final isLoading = ref.watch(isLoadingProvider);
    final currentPage = ref.watch(currentPageNumberProvider);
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

    if (currentPage == null && selectedEntry == null) {
      return const _ContentPlaceholder(
        icon: Icons.menu_book_outlined,
        title: '목차에서 항목을 선택하세요',
        description: '왼쪽 목록에서 페이지를 선택하면 이 영역에 내용이 표시됩니다.',
      );
    }

    final targetPageNumber = currentPage ?? selectedEntry?.pageNumber;
    _ensurePageControllerInitialized(targetPageNumber);

    final controller = _pageController;
    if (controller == null) {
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
        child: PageView.builder(
          controller: controller,
          scrollDirection: Axis.vertical,
          onPageChanged: _handlePageChanged,
          itemBuilder: (context, index) {
            final pageNumber = index + 1;
            return PageContentView(
              key: ValueKey('page-$pageNumber'),
              pageNumber: pageNumber,
            );
          },
        ),
      ),
    );
  }

  void _ensurePageControllerInitialized(int? pageNumber) {
    if (_listenerAttached || pageNumber == null) {
      return;
    }

    final clamped = pageNumber.clamp(1, 1 << 31);
    final initialPageNumber = (clamped as num).toInt();
    _currentPageIndex = initialPageNumber - 1;
    _pageController = PageController(initialPage: _currentPageIndex);

    ref.listen<int?>(currentPageNumberProvider, (previous, next) {
      if (next == null) {
        return;
      }
      final targetIndex = next - 1;
      if (targetIndex == _currentPageIndex) {
        return;
      }
      if (_isInternalJump) {
        return;
      }
      final controller = _pageController;
      if (controller == null) {
        return;
      }

      _isInternalJump = true;
      controller
          .animateToPage(
        targetIndex,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      )
          .whenComplete(() {
        _currentPageIndex = targetIndex;
        _isInternalJump = false;
      });
    });

    _listenerAttached = true;
  }

  void _handlePageChanged(int index) {
    _currentPageIndex = index;
    final pageNumber = index + 1;
    _isInternalJump = true;
    ref
        .read(pdfProvider.notifier)
        .setCurrentPage(pageNumber)
        .whenComplete(() => _isInternalJump = false);
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }
}
