import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/page_content.dart';
import '../providers/pdf_provider.dart';
import '../services/api_service.dart';
import '../widgets/content_renderer.dart';
import '../widgets/positioned_page_viewer.dart';

class PageContentScreen extends ConsumerStatefulWidget {
  final int pageNumber;
  final String title;

  const PageContentScreen({
    super.key,
    required this.pageNumber,
    required this.title,
  });

  @override
  ConsumerState<PageContentScreen> createState() => _PageContentScreenState();
}

class _PageContentScreenState extends ConsumerState<PageContentScreen> {
  bool _isLoading = false;
  PageContentAnalysisResponse? _analysisResponse;
  String? _errorMessage;
  final ApiService _apiService = ApiService();
  
  // 분석 모드: 기본 또는 상세
  bool _useDetailedAnalysis = true;
  
  // 상세 분석용 추가 데이터
  Size? _pageSize;

  @override
  void initState() {
    super.initState();
    _loadPageAnalysis();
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
    });

    try {
      final response = _useDetailedAnalysis
          ? await _apiService.analyzePageDetailedContent(widget.pageNumber, fileId)
          : await _apiService.analyzePageDetailedContent(widget.pageNumber, fileId); // 기본도 상세 분석 사용
      
      setState(() {
        _analysisResponse = response;
        _isLoading = false;
        
        // 페이지 크기 추정 (A4 기본값 또는 콘텐츠 범위에서 계산)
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

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.title} - 페이지 ${widget.pageNumber}'),
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        actions: [
          // 분석 모드 토글
          PopupMenuButton<String>(
            icon: Icon(_useDetailedAnalysis ? Icons.view_module : Icons.list),
            tooltip: '렌더링 모드',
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
            icon: const Icon(Icons.refresh),
            onPressed: _loadPageAnalysis,
            tooltip: '새로고침',
          ),
          if (_analysisResponse != null)
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: _showContentStats,
              tooltip: '콘텐츠 통계',
            ),
        ],
      ),
      body: Column(
        children: [
          // 페이지 정보 및 통계 표시
          if (_analysisResponse != null) ...[
            ContentStatsWidget(contentItems: _analysisResponse!.content),
            const Divider(height: 1),
          ],

          // 내용 표시 영역
          Expanded(
            child: _buildContentArea(),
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

    // 상세 분석 모드인 경우 2D 위치 기반 렌더링 사용
    if (_useDetailedAnalysis) {
      return PositionedPageViewer(
        contentItems: _analysisResponse!.content,
        pageSize: _pageSize,
      );
    }
    
    // 기본 모드인 경우 기존 목록 렌더링 사용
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
      builder: (context) => AlertDialog(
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
            onPressed: () => Navigator.of(context).pop(),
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
  
  /// 콘텐츠 범위에서 페이지 크기 추정
  Size _estimatePageSize(List<PageContentItem> items) {
    if (items.isEmpty) {
      return const Size(595, 842); // A4 기본값
    }
    
    double maxX = 0;
    double maxY = 0;
    
    for (final item in items) {
      final rightEdge = item.x + item.width;
      final bottomEdge = item.y + item.height;
      
      if (rightEdge > maxX) maxX = rightEdge;
      if (bottomEdge > maxY) maxY = bottomEdge;
    }
    
    // 여유 공간 추가 (10% 마진)
    maxX *= 1.1;
    maxY *= 1.1;
    
    // 최소 크기 보장
    maxX = maxX < 400 ? 595 : maxX;
    maxY = maxY < 400 ? 842 : maxY;
    
    return Size(maxX, maxY);
  }
}