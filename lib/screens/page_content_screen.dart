import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_content.dart';
import '../providers/pdf_provider.dart';
import '../services/api_service.dart';
import '../widgets/content_renderer.dart';
import '../widgets/positioned_page_viewer.dart';

class PageContentScreen extends StatelessWidget {
  final int pageNumber;
  final String title;

  const PageContentScreen({
    super.key,
    required this.pageNumber,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: PageContentView(
          pageNumber: pageNumber,
          title: title,
        ),
      ),
    );
  }
}

class PageContentView extends ConsumerStatefulWidget {
  final int pageNumber;
  final String title;
  final VoidCallback? onClose;

  const PageContentView({
    super.key,
    required this.pageNumber,
    required this.title,
    this.onClose,
  });

  @override
  ConsumerState<PageContentView> createState() => _PageContentViewState();
}

class _PageContentViewState extends ConsumerState<PageContentView> {
  bool _isLoading = false;
  PageContentAnalysisResponse? _analysisResponse;
  String? _errorMessage;
  final ApiService _apiService = ApiService();

  bool _useDetailedAnalysis = true;
  Size? _pageSize;

  @override
  void initState() {
    super.initState();
    _loadPageAnalysis();
  }

  @override
  void didUpdateWidget(PageContentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _loadPageAnalysis();
    }
  }

  Future<void> _loadPageAnalysis() async {
    final fileId = ref.read(fileIdProvider);
    if (fileId == null) {
      setState(() {
        _errorMessage = '파일 ID가 없습니다.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _analysisResponse = null;
    });

    try {
      final response = await _apiService.analyzePageDetailedContent(
        widget.pageNumber,
        fileId,
      );

      setState(() {
        _analysisResponse = response;
        _isLoading = false;
        if (_analysisResponse!.content.isNotEmpty) {
          _pageSize = _estimatePageSize(_analysisResponse!.content);
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(context),
          const SizedBox(height: 8),
          if (_analysisResponse != null) ...[
            ContentStatsWidget(contentItems: _analysisResponse!.content),
            const Divider(height: 1),
          ],
          const SizedBox(height: 8),
          Expanded(child: _buildContentArea()),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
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
                  widget.title,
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
          PopupMenuButton<String>(
            tooltip: '렌더링 모드',
            icon: Icon(
              _useDetailedAnalysis ? Icons.view_module : Icons.list,
              color: Colors.blue.shade600,
            ),
            onSelected: (value) {
              setState(() {
                _useDetailedAnalysis = value == 'detailed';
              });
              _loadPageAnalysis();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'detailed',
                child: Row(
                  children: [
                    Icon(
                      Icons.view_module,
                      color: _useDetailedAnalysis ? Colors.blue : null,
                    ),
                    const SizedBox(width: 8),
                    const Text('2D 정밀 렌더링'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'basic',
                child: Row(
                  children: [
                    Icon(
                      Icons.list,
                      color: !_useDetailedAnalysis ? Colors.blue : null,
                    ),
                    const SizedBox(width: 8),
                    const Text('순차 목록 보기'),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: '새로고침',
            icon: const Icon(Icons.refresh),
            onPressed: _isLoading ? null : _loadPageAnalysis,
          ),
          IconButton(
            tooltip: '콘텐츠 통계',
            icon: const Icon(Icons.info_outline),
            onPressed: _analysisResponse == null ? null : _showContentStats,
          ),
          if (widget.onClose != null)
            IconButton(
              tooltip: '닫기',
              icon: const Icon(Icons.close),
              onPressed: widget.onClose,
            ),
        ],
      ),
    );
  }

  Widget _buildContentArea() {
    if (_isLoading) {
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
              'LaTeX, SVG, PNG 콘텐츠를 추출하고 있습니다.',
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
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
                _errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.red.shade600),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadPageAnalysis,
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }

    if (_analysisResponse == null || _analysisResponse!.content.isEmpty) {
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
              '이 페이지에는 텍스트나 이미지가 없거나\n분석할 수 없는 형태일 수 있습니다.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadPageAnalysis,
              child: const Text('다시 분석'),
            ),
          ],
        ),
      );
    }

    if (_useDetailedAnalysis) {
      return PositionedPageViewer(
        contentItems: _analysisResponse!.content,
        pageSize: _pageSize,
      );
    }

    return PageContentListView(
      contentItems: _analysisResponse!.content,
    );
  }

  void _showContentStats() {
    if (_analysisResponse == null) return;

    final items = _analysisResponse!.content;
    final textCount = items.where((item) => item.isText).length;
    final latexCount = items.where((item) => item.isLatex).length;
    final svgCount = items.where((item) => item.isSvg).length;
    final pngCount = items.where((item) => item.isPng).length;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('콘텐츠 분석 결과'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildStatRow('총 항목', items.length.toString()),
            _buildStatRow('일반 텍스트', textCount.toString()),
            _buildStatRow('LaTeX 수식', latexCount.toString()),
            _buildStatRow('SVG 벡터', svgCount.toString()),
            _buildStatRow('PNG 이미지', pngCount.toString()),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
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
