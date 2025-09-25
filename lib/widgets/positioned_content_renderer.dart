// lib/widgets/positioned_content_renderer.dart
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

/// pageJson 스키마 예)
/// {
///   "page_size": {"width": 595.0, "height": 842.0},
///   "content": [
///     {
///       "type":"svg"|"text"|"png"|"jpeg"|"jpg"|"webp",
///       "contents":"<svg ...>"|"data:image/png;base64,......"|"텍스트",
///       "bbox":[x0,y0,x1,y1],
///       "metadata":{
///         "font_name":"Arial,Bold",
///         "font_size":9.96,
///         "color":0,
///         "is_subscript":false,
///         "is_superscript":false,
///         "font_flags": 0 // (옵션) italic/bold 힌트
///       }
///     }
///   ]
/// }
///
/// Renders the vector/text/image primitives returned by the backend analysis.
///
/// The widget expects coordinates expressed with the top-left corner as the
/// origin. Set [invertY] to `true` if the payload was generated with a
/// bottom-left origin.
class PositionedContentRenderer extends StatelessWidget {
  final Map<String, dynamic> pageJson;

  /// 화면에 보일 최대 폭. 비율 유지해서 높이가 자동 계산됩니다.
  final double maxWidth;

  /// 서버 좌표계가 좌하단 원점이면 true로 설정해 y를 뒤집습니다.
  final bool invertY;

  const PositionedContentRenderer({
    super.key,
    required this.pageJson,
    required this.maxWidth,
    this.invertY = false,
  });

  @override
  Widget build(BuildContext context) {
    final pageSize = (pageJson['page_size'] as Map).cast<String, dynamic>();
    final pageW = (pageSize['width'] as num).toDouble();
    final pageH = (pageSize['height'] as num).toDouble();

    final scale = maxWidth / pageW;
    final targetH = pageH * scale;

    final items = (pageJson['content'] as List?)?.cast<dynamic>() ?? const [];

    return SizedBox(
      width: maxWidth,
      height: targetH,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final raw in items)
            if (raw is Map &&
                raw['bbox'] is List &&
                (raw['bbox'] as List).length == 4)
              _buildItem(raw.cast<String, dynamic>(), pageW, pageH, scale),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Item builder
  // ---------------------------------------------------------------------------

  Widget _buildItem(
      Map<String, dynamic> item, double _pageW, double pageH, double scale) {
    final bbox = _parseBbox(item['bbox']);
    double left = bbox[0] * scale;
    double top = bbox[1] * scale;
    final width = (bbox[2] - bbox[0]) * scale;
    final height = (bbox[3] - bbox[1]) * scale;

    // 좌표계가 좌하단 원점이면 y 뒤집기
    if (invertY) {
      final y0 = bbox[1];
      final h = bbox[3] - bbox[1];
      top = (pageH - (y0 + h)) * scale;
    }

    final type = (item['type'] as String).toLowerCase();
    switch (type) {
      case 'svg':
        return Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: SvgPicture.string(
            item['contents'] as String? ?? '<svg/>',
            fit: BoxFit.fill,
            allowDrawingOutsideViewBox: true,
          ),
        );

      case 'path':
        return Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: _buildPathPainter(item, Size(width, height)),
        );

      case 'png':
      case 'jpeg':
      case 'jpg':
      case 'webp':
        // 이미지 Data URL 지원
        return Positioned(
          left: left,
          top: top,
          width: width,
          height: height,
          child: Image.memory(
            _decodeDataUrl(item['contents'] as String? ?? ''),
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          ),
        );

      case 'text':
        return _buildText(item, left, top, width, height, scale);

      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildPathPainter(Map<String, dynamic> item, Size size) {
    final commands = (item['contents'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final bbox =
        (item['bbox'] as List).cast<num>().map((e) => e.toDouble()).toList();
    final meta =
        (item['metadata'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CustomPaint(
      size: size,
      painter: PdfPathPainter(
        commands: commands,
        bbox: bbox,
        metadata: meta,
      ),
    );
  }

  Widget _buildText(
    Map<String, dynamic> item,
    double left,
    double top,
    double width,
    double height,
    double scale,
  ) {
    final meta =
        (item['metadata'] as Map?)?.cast<String, dynamic>() ?? const {};
    final baseStyle = _styleFromMeta(meta, scale: scale);
    final isSub = meta['is_subscript'] == true;
    final isSup = meta['is_superscript'] == true;
    final rotationDegrees = (meta['rotation'] as num?)?.toDouble() ?? 0.0;
    final contents = (item['contents'] as String?) ?? '';

    final parsed = _parseBoth(
      contents,
      baseStyle,
      forceSup: isSup,
      forceSub: isSub,
      scale: scale,
    );

    final measured = _measureRichText(parsed.measure, baseStyle, 10000);
    double baseWidth = measured.width;
    double baseHeight = measured.height;

    if (baseWidth <= 0) {
      baseWidth = width > 0 ? width : 1.0;
    }
    if (baseHeight <= 0) {
      baseHeight = height > 0 ? height : 1.0;
    }

    double normalizedRotation = rotationDegrees % 360.0;
    if (normalizedRotation < 0) {
      normalizedRotation += 360.0;
    }

    double containerWidth = width > 0 ? width : baseWidth;
    double containerHeight = height > 0 ? height : baseHeight;

    final richText = RichText(
      text: TextSpan(style: baseStyle, children: parsed.render),
      textAlign: TextAlign.left,
      maxLines: null,
    );

    Widget child = SizedBox(
      width: baseWidth,
      height: baseHeight,
      child: richText,
    );

    final int quarterTurns = (normalizedRotation / 90.0).round() % 4;
    final bool isMultipleOf90 =
        (normalizedRotation - quarterTurns * 90.0).abs() < 0.5;

    if (isMultipleOf90 && quarterTurns != 0) {
      final rotatedWidth = quarterTurns % 2 == 0 ? baseWidth : baseHeight;
      final rotatedHeight = quarterTurns % 2 == 0 ? baseHeight : baseWidth;
      containerWidth = width > 0 ? width : rotatedWidth;
      containerHeight = height > 0 ? height : rotatedHeight;
      child = Align(
        alignment: Alignment.topLeft,
        child: RotatedBox(
          quarterTurns: quarterTurns,
          child: SizedBox(
            width: baseWidth,
            height: baseHeight,
            child: richText,
          ),
        ),
      );
    } else if (normalizedRotation.abs() > 0.5 &&
        (normalizedRotation - 360.0).abs() > 0.5) {
      final theta = normalizedRotation * math.pi / 180.0;
      final metrics = _computeRotatedMetrics(baseWidth, baseHeight, theta);
      containerWidth = width > 0 ? width : metrics.width;
      containerHeight = height > 0 ? height : metrics.height;
      child = Transform.translate(
        offset: metrics.translation,
        child: Transform.rotate(
          angle: theta,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: baseWidth,
            height: baseHeight,
            child: richText,
          ),
        ),
      );
    } else {
      containerWidth = math.max(containerWidth, baseWidth);
      containerHeight = math.max(containerHeight, baseHeight);
      child = SizedBox(
        width: containerWidth,
        height: containerHeight,
        child: richText,
      );
    }

    return Positioned(
      left: left,
      top: top,
      width: containerWidth,
      height: containerHeight,
      child: child,
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  List<double> _parseBbox(dynamic bbox) {
    final l = (bbox as List).cast<num>().map((e) => e.toDouble()).toList();
    return l.length == 4 ? l : const [0, 0, 0, 0];
  }

  // color가 0(=0x000000) 형태로 오면 알파가 없어 투명 처리됨 → 알파 채우기
  Color _fixColorInt(int? v) {
    if (v == null) return Colors.black;
    if (v <= 0xFFFFFF) return Color(0xFF000000 | v);
    return Color(v);
  }

  TextStyle _styleFromMeta(Map<String, dynamic> meta, {required double scale}) {
    final rawName = (meta['font_name'] as String?) ?? '';
    final fs = ((meta['font_size'] as num?)?.toDouble() ?? 10.0) * scale;
    final colorInt = meta['color'] as int?;
    final flags = (meta['font_flags'] as int?) ?? 0;

    final isBold = rawName.contains('Bold') || (flags & 2) != 0;
    final isItalic = rawName.contains('Italic') || (flags & 1) != 0;

    // 필요 시 프로젝트에 폰트 등록 후 매핑(예: Arial → Roboto)하세요.
    const family = 'Roboto';

    return TextStyle(
      fontFamily: family,
      fontSize: fs,
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
      fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
      color: _fixColorInt(colorInt),
      height: 1.0,
    );
  }

  // superscript 렌더용
  InlineSpan _supSpan(String text, TextStyle base, double scale) => WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, -3 * scale),
          child: Text(
            text,
            style: base.copyWith(fontSize: base.fontSize! * 0.75),
          ),
        ),
      );

  InlineSpan _subSpan(String text, TextStyle base, double scale) => WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: Transform.translate(
          offset: Offset(0, 3 * scale),
          child: Text(
            text,
            style: base.copyWith(fontSize: base.fontSize! * 0.75),
          ),
        ),
      );
  // 렌더용(WidgetSpan 포함) + 측정용(TextSpan-only) 스팬을 동시에 생성
  _ParsedSpans _parseBoth(
    String s,
    TextStyle style, {
    required bool forceSup,
    required bool forceSub,
    required double scale,
  }) {
    // 강제 sup/sub (메타 플래그)인 경우
    if (forceSup) {
      final small = style.copyWith(fontSize: style.fontSize! * 0.75);
      return _ParsedSpans(
        [_supSpan(s, style, scale)], // render
        [TextSpan(text: s, style: small)], // measure
      );
    }
    if (forceSub) {
      final small = style.copyWith(fontSize: style.fontSize! * 0.75);
      return _ParsedSpans(
        [_subSpan(s, style, scale)],
        [TextSpan(text: s, style: small)],
      );
    }

    // "V^{CORE}" 또는 "V_{DD}" 같은 마크업 처리
    final render = <InlineSpan>[];
    final measure = <InlineSpan>[];

    final reg = RegExp(r'(.*?)(\^\{.*?\}|_\{.*?\})');
    var rest = s;

    while (rest.isNotEmpty) {
      final match = reg.firstMatch(rest);
      if (match == null) {
        render.add(TextSpan(text: rest, style: style));
        measure.add(TextSpan(text: rest, style: style));
        break;
      }

      final leading = match.group(1)!;
      if (leading.isNotEmpty) {
        render.add(TextSpan(text: leading, style: style));
        measure.add(TextSpan(text: leading, style: style));
      }

      final token = match.group(2)!;
      final content = token.substring(2, token.length - 1);
      final small = style.copyWith(fontSize: style.fontSize! * 0.75);
      if (token.startsWith('^{')) {
        render.add(_supSpan(content, style, scale));
      } else {
        render.add(_subSpan(content, style, scale));
      }
      measure.add(TextSpan(text: content, style: small));

      rest = rest.substring(match.end);
    }

    return _ParsedSpans(render, measure);
  }

  _RotatedMetrics _computeRotatedMetrics(
    double width,
    double height,
    double theta,
  ) {
    final cosT = math.cos(theta);
    final sinT = math.sin(theta);
    final points = <Offset>[
      const Offset(0, 0),
      Offset(width * cosT, width * sinT),
      Offset(-height * sinT, height * cosT),
      Offset(width * cosT - height * sinT, width * sinT + height * cosT),
    ];

    double minX = points.first.dx;
    double minY = points.first.dy;
    double maxX = points.first.dx;
    double maxY = points.first.dy;

    for (final point in points.skip(1)) {
      if (point.dx < minX) minX = point.dx;
      if (point.dy < minY) minY = point.dy;
      if (point.dx > maxX) maxX = point.dx;
      if (point.dy > maxY) maxY = point.dy;
    }

    return _RotatedMetrics(
      Offset(-minX, -minY),
      maxX - minX,
      maxY - minY,
    );
  }

  Size _measureRichText(
      List<InlineSpan> spans, TextStyle base, double maxWidth) {
    // 측정용 스팬은 TextSpan만 들어오도록 보장됨 (_parseBoth.measure)
    final tp = TextPainter(
      text: TextSpan(style: base, children: spans),
      textDirection: TextDirection.ltr,
      maxLines: null,
    )..layout(minWidth: 0, maxWidth: maxWidth);
    return tp.size;
  }

  Uint8List _decodeDataUrl(String dataUrl) {
    final idx = dataUrl.indexOf('base64,');
    final b64 = idx >= 0 ? dataUrl.substring(idx + 7) : dataUrl;
    return base64Decode(b64);
  }
}

class _ParsedSpans {
  final List<InlineSpan> render; // 실제 표시(WidgetSpan 포함 가능)
  final List<InlineSpan> measure; // 측정 전용(TextSpan만)
  _ParsedSpans(this.render, this.measure);
}

class _RotatedMetrics {
  const _RotatedMetrics(this.translation, this.width, this.height);

  final Offset translation;
  final double width;
  final double height;
}

class PdfPathPainter extends CustomPainter {
  PdfPathPainter({
    required this.commands,
    required this.bbox,
    required this.metadata,
  });

  final List<Map<String, dynamic>> commands;
  final List<double> bbox; // [x0, y0, x1, y1] in PDF coords
  final Map<String, dynamic> metadata;

  @override
  void paint(Canvas canvas, Size size) {
    if (bbox.length != 4 || commands.isEmpty) {
      return;
    }

    final double left = bbox[0];
    final double bottom = bbox[1];
    final double right = bbox[2];
    final double top = bbox[3];

    final double widthPdf = (right - left).abs().clamp(1e-6, double.infinity);
    final double heightPdf = (top - bottom).abs().clamp(1e-6, double.infinity);
    final double scaleX = size.width / widthPdf;
    final double scaleY = size.height / heightPdf;

    double localX(double x) => (x - left) * scaleX;
    double localY(double y) => (y - bottom) * scaleY;

    final path = Path();
    for (final cmd in commands) {
      final op = cmd['op'] as String? ?? '';
      switch (op) {
        case 'move':
          final point = (cmd['point'] as List?)?.cast<num>();
          if (point != null && point.length == 2) {
            path.moveTo(
                localX(point[0].toDouble()), localY(point[1].toDouble()));
          }
          break;
        case 'line':
          final point = (cmd['point'] as List?)?.cast<num>();
          if (point != null && point.length == 2) {
            path.lineTo(
                localX(point[0].toDouble()), localY(point[1].toDouble()));
          }
          break;
        case 'curve':
          final pts = (cmd['points'] as List?)?.cast<List>();
          if (pts != null && pts.length == 3) {
            final c1 = pts[0].cast<num>();
            final c2 = pts[1].cast<num>();
            final end = pts[2].cast<num>();
            path.cubicTo(
              localX(c1[0].toDouble()),
              localY(c1[1].toDouble()),
              localX(c2[0].toDouble()),
              localY(c2[1].toDouble()),
              localX(end[0].toDouble()),
              localY(end[1].toDouble()),
            );
          }
          break;
        case 'close':
          path.close();
          break;
        default:
          break;
      }
    }

    final double fillOpacity =
        (metadata['fill_opacity'] as num?)?.toDouble() ?? 1.0;
    final double strokeOpacity =
        (metadata['stroke_opacity'] as num?)?.toDouble() ?? 1.0;
    final Color? fillColor =
        _parseHexColor(metadata['fill_color'] as String?, fillOpacity);
    final Color? strokeColor =
        _parseHexColor(metadata['stroke_color'] as String?, strokeOpacity);
    final double strokeWidth =
        ((metadata['stroke_width'] as num?)?.toDouble() ?? 0.0) *
            ((scaleX + scaleY) / 2.0);

    if (fillColor != null) {
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = fillColor;
      canvas.drawPath(path, fillPaint);
    }

    if (strokeColor != null && strokeWidth > 0.01) {
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..color = strokeColor
        ..strokeWidth = strokeWidth
        ..strokeCap = _mapStrokeCap(metadata['line_cap'] as String?)
        ..strokeJoin = _mapStrokeJoin(metadata['line_join'] as String?);
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant PdfPathPainter oldDelegate) => true;

  Color? _parseHexColor(String? hex, double opacity) {
    if (hex == null || hex.isEmpty || hex == 'none') {
      return null;
    }
    final value = int.tryParse(hex.replaceAll('#', ''), radix: 16);
    if (value == null) {
      return null;
    }
    final alpha = (opacity.clamp(0.0, 1.0) * 255).round();
    final r = (value >> 16) & 0xFF;
    final g = (value >> 8) & 0xFF;
    final b = value & 0xFF;
    return Color.fromARGB(alpha, r, g, b);
  }

  StrokeCap _mapStrokeCap(String? cap) {
    switch (cap) {
      case 'round':
        return StrokeCap.round;
      case 'square':
        return StrokeCap.square;
      default:
        return StrokeCap.butt;
    }
  }

  StrokeJoin _mapStrokeJoin(String? join) {
    switch (join) {
      case 'round':
        return StrokeJoin.round;
      case 'bevel':
        return StrokeJoin.bevel;
      default:
        return StrokeJoin.miter;
    }
  }
}
