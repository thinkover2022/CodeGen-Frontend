import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_content.dart';
import '../providers/pdf_provider.dart';
import '../widgets/positioned_page_viewer.dart';

/// Standalone screen version of [PageContentView] used for deep links/debug.
class PageContentScreen extends StatelessWidget {
  final int pageNumber;

  const PageContentScreen({
    super.key,
    required this.pageNumber,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: AbsorbPointer(
          child: PageContentView(
            pageNumber: pageNumber,
          ),
        ),
      ),
    );
  }
}

/// Renders analysed content for a single page while reacting to Riverpod state.
class PageContentView extends ConsumerStatefulWidget {
  final int pageNumber;

  const PageContentView({
    super.key,
    required this.pageNumber,
  });

  @override
  ConsumerState<PageContentView> createState() => _PageContentViewState();
}

/// Stateful logic that reacts to asynchronous page analysis results.
class _PageContentViewState extends ConsumerState<PageContentView> {
  bool _isRefreshing = false;

  @override
  Widget build(BuildContext context) {
    final pageContentAsync = ref.watch(pageContentProvider(widget.pageNumber));

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: pageContentAsync.when(
        loading: _buildLoadingView,
        error: (error, _) => _buildErrorView(error.toString()),
        data: (data) => _buildContentView(data),
      ),
    );
  }

  /// Builds the loading placeholder shown while the backend responds.
  Widget _buildLoadingView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            '페이지 분석 중...',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Text(
            '콘텐츠를 불러오고 있습니다.',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// Builds an error placeholder with a retry button.
  Widget _buildErrorView(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            '분석 오류',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.red.shade600),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _handleRefresh,
            child: const Text('다시 시도'),
          ),
        ],
      ),
    );
  }

  /// Renders the detailed page content using [PositionedPageViewer].
  Widget _buildContentView(PageContentAnalysisResponse response) {
    if (response.content.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.description,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              '분석된 콘텐츠가 없습니다',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '이 페이지에는 표시할 콘텐츠가 없거나\n분석할 수 없는 형태일 수 있습니다.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _handleRefresh,
              child: const Text('다시 분석'),
            ),
          ],
        ),
      );
    }

    final pageSize = _estimatePageSize(response.content);

    return PositionedPageViewer(
      contentItems: response.content,
      pageSize: pageSize,
    );
  }

  /// Forces a fresh analysis for the current page.
  Future<void> _handleRefresh() async {
    if (_isRefreshing) return;
    setState(() {
      _isRefreshing = true;
    });
    try {
      await ref
          .read(pdfProvider.notifier)
          .refreshPageContent(widget.pageNumber);
      ref.invalidate(pageContentProvider(widget.pageNumber));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('페이지를 새로고침하는 중 오류가 발생했습니다: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  /// Estimates the original PDF page size from the analysed items.
  Size _estimatePageSize(List<PageContentItem> items) {
    if (items.isEmpty) {
      return const Size(595, 842);
    }

    double maxX = 0;
    double maxY = 0;

    for (final item in items) {
      final rightEdge = item.x + item.width;
      final bottomEdge = item.y + item.height;
      if (rightEdge > maxX) maxX = rightEdge;
      if (bottomEdge > maxY) maxY = bottomEdge;
    }

    maxX *= 1.1;
    maxY *= 1.1;

    maxX = maxX < 400 ? 595 : maxX;
    maxY = maxY < 400 ? 842 : maxY;

    return Size(maxX, maxY);
  }
}
