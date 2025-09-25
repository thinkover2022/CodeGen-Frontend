import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/pdf_provider.dart';
import '../screens/page_content_screen.dart';
import '../widgets/table_of_contents_list.dart';
import '../widgets/upload_section.dart';

/// Root page that wires the upload panel, table of contents and page viewer.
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

/// Adjustable split view allowing the TOC column to be resized at runtime.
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

/// Narrow drag handle between the sidebar and the content pane.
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

/// Displays the upload controls, error message and table of contents list.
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

/// Highlights backend errors in the sidebar.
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

/// Reusable card indicating the current state of the content viewer.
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

/// Displays analysed PDF pages in a scrollable list tied to the state cache.
class _ContentViewer extends ConsumerStatefulWidget {
  const _ContentViewer();

  @override
  ConsumerState<_ContentViewer> createState() => _ContentViewerState();
}

class _ContentViewerState extends ConsumerState<_ContentViewer> {
  ScrollController? _scrollController;
  ProviderSubscription<int?>? _pageSubscription;
  bool _shouldJumpToPending = false;
  double _viewportExtent = 0;
  int _totalPages = 1;
  int _currentPageIndex = 0;
  int? _lastNotifiedPage;
  int? _pendingJumpPage;
  DateTime? _lastScrollHandledAt;

  static const Duration _scrollCooldown = Duration(milliseconds: 200);

  @override
  void initState() {
    super.initState();
    _pageSubscription =
        ref.listenManual<int?>(currentPageNumberProvider, (previous, next) {
      if (next == null) {
        return;
      }
      if (_lastNotifiedPage != null && next == _lastNotifiedPage) {
        return;
      }
      _pendingJumpPage = next;
      _shouldJumpToPending = true;
      _scheduleJump();
    });
  }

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

    final targetPageNumber = currentPage ?? selectedEntry?.pageNumber;
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportExtent = constraints.maxHeight;
        if (viewportExtent <= 0) {
          return const SizedBox.shrink();
        }

        _viewportExtent = viewportExtent;
        _ensureScrollSetup(targetPageNumber);

        final totalPages = _resolveTotalPages(ref, targetPageNumber);
        _totalPages = totalPages;
        _pendingJumpPage ??= targetPageNumber;

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _maybeJumpToPending();
        });

        final controller = _scrollController!;
        final itemExtent = _viewportExtent;

        return Scrollbar(
          controller: controller,
          thumbVisibility: true,
          child: ListView.builder(
            controller: controller,
            itemCount: totalPages,
            itemExtent: itemExtent,
            itemBuilder: (context, index) {
              final pageNumber = index + 1;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Card(
                  elevation: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.expand(
                      child: PageContentView(
                        key: ValueKey('page-$pageNumber'),
                        pageNumber: pageNumber,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// Ensures the scroll controller is initialised and, if requested by a
  /// TOC tap, flags the pending page so we can jump once the layout settles.
  void _ensureScrollSetup(int? targetPageNumber) {
    if (_scrollController == null) {
      _scrollController = ScrollController();
      _scrollController!.addListener(_handleScroll);
    }

    if (targetPageNumber != null) {
      _pendingJumpPage = targetPageNumber;
      _shouldJumpToPending = true;
      _scheduleJump();
    }
  }

  /// Keeps [_currentPageIndex] in sync with the scroll offset and notifies
  /// the provider when the user scrolls far enough into a new page.
  void _handleScroll() {
    if (_viewportExtent <= 0 ||
        _scrollController == null) {
      return;
    }

    final now = DateTime.now();
    if (_lastScrollHandledAt != null &&
        now.difference(_lastScrollHandledAt!) < _scrollCooldown) {
      return;
    }
    _lastScrollHandledAt = now;

    final offset = _scrollController!.offset;
    final double ratio = offset / _viewportExtent;
    int index = ratio.floor();
    if (ratio - index > 0.8 && index + 1 < _totalPages) {
      index += 1;
    }
    if (index < 0) {
      index = 0;
    } else if (index >= _totalPages) {
      index = _totalPages - 1;
    }

    if (index == _currentPageIndex) {
      return;
    }

    _currentPageIndex = index;
    final pageNumber = index + 1;
    if (_lastNotifiedPage == pageNumber) {
      return;
    }
    _lastNotifiedPage = pageNumber;
    unawaited(ref.read(pdfProvider.notifier).setCurrentPage(pageNumber));
  }

  /// Defers jump handling until after the current frame completes.
  void _scheduleJump() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeJumpToPending();
    });
  }

  /// Jumps to the pending page when the scroll controller is ready.
  void _maybeJumpToPending() {
    final page = _pendingJumpPage;
    if (page == null || _viewportExtent <= 0 || _scrollController == null) {
      return;
    }

    if (!_scrollController!.hasClients) {
      _scheduleJump();
      return;
    }

    int clampedPage = page;
    if (clampedPage < 1) {
      clampedPage = 1;
    } else if (clampedPage > _totalPages) {
      clampedPage = _totalPages;
    }

    final targetIndex = clampedPage - 1;
    _currentPageIndex = targetIndex;
    if (_shouldJumpToPending && _scrollController!.hasClients) {
      final targetOffset = targetIndex * _viewportExtent;
      final controller = _scrollController!;
      final maxOffset = controller.position.maxScrollExtent;
      final double clampedOffset =
          targetOffset.clamp(0.0, maxOffset).toDouble();
      controller.jumpTo(clampedOffset);
    }
    _shouldJumpToPending = false;
    _pendingJumpPage = null;
  }

  /// Determines how many pages to show based on TOC size, cached pages and
  /// the currently requested target.
  int _resolveTotalPages(WidgetRef ref, int? targetPageNumber) {
    final contents = ref.watch(contentsProvider);
    final cacheKeys = ref.watch(pageCacheKeysProvider);
    final maxTocPage = contents.isEmpty
        ? 0
        : contents
            .map((entry) => entry.pageNumber)
            .reduce((a, b) => a > b ? a : b);
    final maxCachedPage = cacheKeys.isEmpty ? 0 : cacheKeys.last;
    final currentTarget = targetPageNumber ?? 1;

    final maxPage = [maxTocPage, maxCachedPage, currentTarget]
        .reduce((a, b) => a > b ? a : b);
    final minimum = currentTarget + 2;
    final candidates = [maxPage, minimum, 1];
    return candidates.reduce((a, b) => a > b ? a : b);
  }

  @override
  void dispose() {
    _pageSubscription?.close();
    _scrollController?.dispose();
    super.dispose();
  }
}
