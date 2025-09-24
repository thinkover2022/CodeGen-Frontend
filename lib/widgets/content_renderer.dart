import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../models/page_content.dart';

/// 페이지 콘텐츠 아이템을 렌더링하는 위젯
class ContentRenderer extends StatelessWidget {
  final PageContentItem item;
  final double? width;
  final EdgeInsetsGeometry? padding;

  const ContentRenderer({
    super.key,
    required this.item,
    this.width,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: padding ?? const EdgeInsets.symmetric(vertical: 4.0, horizontal: 8.0),
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    switch (item.type) {
      case 'text':
        return _buildTextContent(context);
      case 'svg':
        return _buildSvgContent(context);
      case 'png':
        return _buildPngContent(context);
      case 'path':
        return _buildErrorWidget('경로 기반 도형은 위치 보기에서만 지원됩니다.');
      default:
        return _buildErrorWidget('알 수 없는 콘텐츠 타입: ${item.type}');
    }
  }

  /// 텍스트 콘텐츠 렌더링 (LaTeX 지원)
  Widget _buildTextContent(BuildContext context) {
    if (item.isLatex) {
      return _buildLatexText(context);
    } else {
      return _buildPlainText(context);
    }
  }

  /// LaTeX 텍스트 렌더링 (간단한 포맷팅으로 대체)
  Widget _buildLatexText(BuildContext context) {
    final String raw = item.contents as String? ?? '';
    return Card(
      elevation: 1,
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.functions, size: 16, color: Colors.blue.shade600),
                const SizedBox(width: 4),
                Text(
                  'LaTeX 수식',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blue.shade600,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _formatLatexForDisplay(raw),
              style: const TextStyle(
                fontFamily: 'monospace',
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 일반 텍스트 렌더링
  Widget _buildPlainText(BuildContext context, {String? errorNote}) {
    final String raw = item.contents as String? ?? '';
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              raw,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (errorNote != null) ...[
              const SizedBox(height: 8),
              Text(
                errorNote,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.orange,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// SVG 콘텐츠 렌더링
  Widget _buildSvgContent(BuildContext context) {
    try {
      final String data = item.contents as String? ?? '<svg/>';
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: SvgPicture.string(
            data,
            fit: BoxFit.contain,
            placeholderBuilder: (context) => const Center(
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      );
    } catch (e) {
      return _buildErrorWidget('SVG 렌더링 실패: ${e.toString()}');
    }
  }

  /// PNG 이미지 콘텐츠 렌더링
  Widget _buildPngContent(BuildContext context) {
    try {
      // data:image/png;base64, 부분 제거
      String base64Data = (item.contents as String? ?? '');
      if (base64Data.startsWith('data:image/png;base64,')) {
        base64Data = base64Data.substring('data:image/png;base64,'.length);
      }

      final Uint8List bytes = base64Decode(base64Data);
      
      return Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return _buildErrorWidget('이미지 로딩 실패: ${error.toString()}');
            },
          ),
        ),
      );
    } catch (e) {
      return _buildErrorWidget('PNG 디코딩 실패: ${e.toString()}');
    }
  }

  /// 오류 위젯
  Widget _buildErrorWidget(String message) {
    return Card(
      color: Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Icon(Icons.error, color: Colors.red.shade700, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 페이지 전체 콘텐츠를 렌더링하는 리스트 위젯
class PageContentListView extends StatelessWidget {
  final List<PageContentItem> contentItems;
  final ScrollController? scrollController;

  const PageContentListView({
    super.key,
    required this.contentItems,
    this.scrollController,
  });

  @override
  Widget build(BuildContext context) {
    if (contentItems.isEmpty) {
      return const Center(
        child: Text(
          '표시할 콘텐츠가 없습니다.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(8.0),
      itemCount: contentItems.length,
      itemBuilder: (context, index) {
        final item = contentItems[index];
        
        return Column(
          children: [
            ContentRenderer(
              item: item,
              width: double.infinity,
            ),
            if (index < contentItems.length - 1)
              const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

/// 콘텐츠 타입별 통계 위젯
class ContentStatsWidget extends StatelessWidget {
  final List<PageContentItem> contentItems;

  const ContentStatsWidget({
    super.key,
    required this.contentItems,
  });

  @override
  Widget build(BuildContext context) {
    final textCount = contentItems.where((item) => item.isText).length;
    final latexCount = contentItems.where((item) => item.isLatex).length;
    final svgCount = contentItems.where((item) => item.isSvg).length;
    final pngCount = contentItems.where((item) => item.isPng).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _StatItem(
              icon: Icons.text_fields,
              label: '텍스트',
              count: textCount,
              color: Colors.blue,
            ),
            _StatItem(
              icon: Icons.functions,
              label: 'LaTeX',
              count: latexCount,
              color: Colors.green,
            ),
            _StatItem(
              icon: Icons.timeline,
              label: 'SVG',
              count: svgCount,
              color: Colors.orange,
            ),
            _StatItem(
              icon: Icons.image,
              label: 'PNG',
              count: pngCount,
              color: Colors.red,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final Color color;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          count.toString(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 16,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}

/// LaTeX 텍스트를 읽기 쉬운 형태로 포맷팅하는 유틸리티 함수
String _formatLatexForDisplay(String latex) {
  String formatted = latex;
  
  // 하첨자 변환: _{텍스트} -> (텍스트)
  formatted = formatted.replaceAllMapped(
    RegExp(r'_\{([^}]+)\}'),
    (match) => '₍${match.group(1)}₎',
  );
  
  // 상첨자 변환: ^{텍스트} -> ⁽텍스트⁾
  formatted = formatted.replaceAllMapped(
    RegExp(r'\^\{([^}]+)\}'),
    (match) => '⁽${match.group(1)}⁾',
  );
  
  // 간단한 하첨자: _문자
  formatted = formatted.replaceAllMapped(
    RegExp(r'_([a-zA-Z0-9])'),
    (match) => '₍${match.group(1)}₎',
  );
  
  // 간단한 상첨자: ^문자
  formatted = formatted.replaceAllMapped(
    RegExp(r'\^([a-zA-Z0-9])'),
    (match) => '⁽${match.group(1)}⁾',
  );
  
  return formatted;
}
