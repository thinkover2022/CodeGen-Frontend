import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_svg/svg.dart';
import 'package:pdf_contents_extractor/models/page_content.dart';
import 'package:pdf_contents_extractor/widgets/positioned_content_renderer.dart';

/// 페이지 콘텐츠를 2D 레이아웃으로 표시하는 뷰어 (Stateful, 컨트롤 포함)
class PositionedPageViewer extends StatefulWidget {
  final List<PageContentItem> contentItems;
  final Size? pageSize; // 없으면 bbox로 추정

  const PositionedPageViewer({
    super.key,
    required this.contentItems,
    this.pageSize,
  });

  @override
  State<PositionedPageViewer> createState() => _PositionedPageViewerState();
}

class _PositionedPageViewerState extends State<PositionedPageViewer> {
  double _scaleFactor = 1.0;
  bool _showBoundingBoxes = false;
  String _viewMode = 'positioned'; // 'positioned', 'sequential'

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildControlPanel(),
        Expanded(
          child: _viewMode == 'positioned'
              ? _buildPositionedView()
              : _buildSequentialView(),
        ),
      ],
    );
  }

  // ---------------- Control Panel ----------------
  Widget _buildControlPanel() {
    return Material(
      color: Colors.grey.shade100,
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'positioned', label: Text('Positioned')),
                ButtonSegment(value: 'sequential', label: Text('Sequential')),
              ],
              selected: {_viewMode},
              onSelectionChanged: (s) => setState(() => _viewMode = s.first),
            ),
            const SizedBox(width: 12),
            FilterChip(
              selected: _showBoundingBoxes,
              label: const Text('Bounding Boxes'),
              onSelected: (v) => setState(() => _showBoundingBoxes = v),
            ),
            const SizedBox(width: 12),
            const Text('Scale'),
            Expanded(
              child: Slider(
                value: _scaleFactor,
                min: 0.25,
                max: 3.0,
                divisions: 11,
                label: _scaleFactor.toStringAsFixed(2),
                onChanged: (v) => setState(() => _scaleFactor = v),
              ),
            ),
            IconButton(
              tooltip: 'Reset',
              onPressed: () => setState(() => _scaleFactor = 1.0),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Positioned View ----------------
  Widget _buildPositionedView() {
    // page size 계산: 명시되었으면 사용, 아니면 content bbox에서 추정
    final pageSize = widget.pageSize ?? _inferPageSize(widget.contentItems);
    final pageJson = _toPageJson(widget.contentItems, pageSize);

    final double effectiveMaxWidth = pageSize.width * _scaleFactor;

    return Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: Center(
              child: PositionedContentRenderer(
                pageJson: pageJson,
                maxWidth: effectiveMaxWidth,
              ),
            ),
          ),
        ),
        if (_showBoundingBoxes)
          _buildBboxOverlay(pageJson, effectiveMaxWidth),
      ],
    );
  }

  // ---------------- Sequential View ----------------
  Widget _buildSequentialView() {
    // 읽기 순서로 단순 나열 (y,x)
    final items = List<PageContentItem>.from(widget.contentItems);
    items.sort((a, b) {
      final ay = a.bbox[1];
      final by = b.bbox[1];
      if (ay != by) return ay.compareTo(by);
      return a.bbox[0].compareTo(b.bbox[0]);
    });

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final it = items[i];
        switch (it.type.toLowerCase()) {
          case 'text':
            final color = _colorFromPdfInt((it.metadata['color'] as int?) ?? 0);
            final fs = (it.metadata['font_size'] as num?)?.toDouble() ?? 12.0;
            final textContent = (it.contents as String? ?? '');
            final looksLatex = _looksLikeLatex(textContent);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: looksLatex
                  ? Math.tex(textContent, textStyle: TextStyle(fontSize: fs, color: color))
                  : Text(textContent, style: TextStyle(fontSize: fs, color: color)),
            );
          case 'png':
          case 'jpeg':
          case 'jpg':
          case 'webp':
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Image.memory(_decodeDataUrl(it.contents)),
            );
          case 'svg':
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: SvgPicture.string(it.contents),
            );
          case 'path':
            return const SizedBox.shrink();
          default:
            return const SizedBox.shrink();
        }
      },
    );
  }

  // ---------------- BBox Overlay ----------------
  Widget _buildBboxOverlay(Map<String, dynamic> pageJson, double effectiveMaxWidth) {
    final pageSize = pageJson['page_size'] as Map<String, dynamic>;
    final double pageW = (pageSize['width'] as num).toDouble();
    final double pageH = (pageSize['height'] as num).toDouble();
    final items = (pageJson['content'] as List?) ?? const [];

    final double scale = effectiveMaxWidth / pageW;
    final double targetH = pageH * scale;

    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: effectiveMaxWidth,
          height: targetH,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.topLeft,
            child: Stack(
              children: [
                for (final raw in items)
                  if (raw is Map && raw['bbox'] is List && (raw['bbox'] as List).length == 4)
                    _bboxRect(raw['bbox'] as List),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bboxRect(List bbox) {
    final x0 = (bbox[0] as num).toDouble();
    final y0 = (bbox[1] as num).toDouble();
    final w = ((bbox[2] as num).toDouble() - x0).clamp(0.0, double.infinity);
    final h = ((bbox[3] as num).toDouble() - y0).clamp(0.0, double.infinity);
    return Positioned(
      left: x0,
      top: y0,
      width: w > 0 ? w : null,
      height: h > 0 ? h : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.redAccent.withValues(alpha: 0.7), width: 1),
        ),
      ),
    );
  }

  // ---------------- Helpers ----------------
  Size _inferPageSize(List<PageContentItem> items) {
    double maxX = 0, maxY = 0;
    for (final it in items) {
      maxX = it.bbox[2] > maxX ? it.bbox[2] : maxX;
      maxY = it.bbox[3] > maxY ? it.bbox[3] : maxY;
    }
    // 너무 작게 추정되는 것 방지용 최소치
    return Size(maxX > 100 ? maxX : 595, maxY > 100 ? maxY : 842);
  }

  Map<String, dynamic> _toPageJson(List<PageContentItem> items, Size pageSize) {
    return {
      'page_size': {'width': pageSize.width, 'height': pageSize.height},
      'content': [
        for (final it in items)
          {
            'type': it.type,
            'contents': it.contents,
            'bbox': it.bbox,
            'metadata': it.metadata,
          }
      ]
    };
  }

  // 아래 도우미들은 renderer와 동일 구현 (중복)
  bool _looksLikeLatex(String s) {
    if (s.contains(r'\\text')) return true;
    if (s.contains('^{') || s.contains('_{')) return true;
    if (s.contains(r'\\frac') || s.contains(r'\\alpha')) return true;
    return false;
  }

  Color _colorFromPdfInt(int v) {
    if (v == 0) return Colors.black;
    final r = (v >> 16) & 0xFF;
    final g = (v >> 8) & 0xFF;
    final b = (v) & 0xFF;
    return Color.fromARGB(0xFF, r, g, b);
  }

  Uint8List _decodeDataUrl(String dataUrl) {
    final idx = dataUrl.indexOf('base64,');
    final b64 = idx >= 0 ? dataUrl.substring(idx + 7) : dataUrl;
    return base64Decode(b64);
  }
}
