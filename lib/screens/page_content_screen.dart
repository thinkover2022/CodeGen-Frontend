import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_content.dart';
import '../providers/pdf_provider.dart';
import '../widgets/positioned_page_viewer.dart';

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
        child: PageContentView(
          pageNumber: pageNumber,
        ),
      ),
    );
  }
}

class PageContentView extends ConsumerStatefulWidget {
  final int pageNumber;

  const PageContentView({
    super.key,
    required this.pageNumber,
  });

  @override
  ConsumerState<PageContentView> createState() => _PageContentViewState();
}

class _PageContentViewState extends ConsumerState<PageContentView> {
  bool _isRefreshing = false;

  @override
  Widget build(BuildContext context) {
    final pageContentAsync = ref.watch(pageContentProvider(widget.pageNumber));

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(
            context,
            isLoading: pageContentAsync.isLoading,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: pageContentAsync.when(
              loading: _buildLoadingView,
              error: (error, _) => _buildErrorView(error.toString()),
              data: (data) => _buildContentView(data),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool isLoading,
  }) {
    final theme = Theme.of(context);
    final entries = ref.watch(contentsProvider);

    String title = '페이지 ${widget.pageNumber}';
    for (final entry in entries) {
      if (entry.pageNumber == widget.pageNumber) {
        title = entry.title;
        break;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '페이지 ${widget.pageNumber}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '새로고침',
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: isLoading || _isRefreshing ? null : _handleRefresh,
          ),
        ],
      ),
    );
  }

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
