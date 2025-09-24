import 'package:flutter/material.dart';

import '../models/contents_entry.dart';
import '../screens/page_content_screen.dart';

class PageContentOverlay {
  static OverlayEntry? _entry;
  static final ValueNotifier<_OverlayState?> _stateNotifier =
      ValueNotifier<_OverlayState?>(null);

  static void show(BuildContext context, ContentsEntry entry) {
    final overlay = Overlay.of(context, rootOverlay: true);
    if (overlay == null) {
      return;
    }

    final currentState = _stateNotifier.value;
    final nextState = _OverlayState(
      pageNumber: entry.pageNumber,
      title: entry.title,
      position: currentState?.position ?? const Offset(80, 80),
      size: currentState?.size,
    );
    _stateNotifier.value = nextState;

    if (_entry == null) {
      _entry = OverlayEntry(
        builder: (context) => _OverlayPanel(stateNotifier: _stateNotifier),
      );
      overlay.insert(_entry!);
    }
  }

  static void hide() {
    _stateNotifier.value = null;
    _entry?.remove();
    _entry = null;
  }

  static void updatePosition(Offset position) {
    final state = _stateNotifier.value;
    if (state == null) return;
    _stateNotifier.value = state.copyWith(position: position);
  }

  static void updateSize(Size size) {
    final state = _stateNotifier.value;
    if (state == null) return;
    _stateNotifier.value = state.copyWith(size: size);
  }
}

class _OverlayPanel extends StatefulWidget {
  const _OverlayPanel({required this.stateNotifier});

  final ValueNotifier<_OverlayState?> stateNotifier;

  @override
  State<_OverlayPanel> createState() => _OverlayPanelState();
}

class _OverlayPanelState extends State<_OverlayPanel> {
  Offset _dragOffset = Offset.zero;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_OverlayState?>(
      valueListenable: widget.stateNotifier,
      builder: (context, state, _) {
        if (state == null) {
          return const SizedBox.shrink();
        }

        final media = MediaQuery.of(context);
        final defaultWidth = media.size.width * 0.75;
        final defaultHeight = media.size.height * 0.75;
        final panelWidth = state.size?.width ?? defaultWidth;
        final panelHeight = state.size?.height ?? defaultHeight;

        return Positioned(
          left: state.position.dx,
          top: state.position.dy,
          child: Material(
            elevation: 12,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: media.size.width * 0.9,
                maxHeight: media.size.height * 0.9,
                minWidth: 320,
                minHeight: 320,
              ),
              child: SizedBox(
                width: panelWidth,
                height: panelHeight,
                child: Column(
                  children: [
                    GestureDetector(
                      onPanStart: (details) {
                        _dragOffset = state.position - details.globalPosition;
                      },
                      onPanUpdate: (details) {
                        final newPos = details.globalPosition + _dragOffset;
                        PageContentOverlay.updatePosition(newPos);
                      },
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.blueGrey.shade700,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${state.title} (p.${state.pageNumber})',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              iconSize: 20,
                              onPressed: PageContentOverlay.hide,
                              icon:
                                  const Icon(Icons.close, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: PageContentView(
                        pageNumber: state.pageNumber,
                        title: state.title,
                        onClose: PageContentOverlay.hide,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _OverlayState {
  const _OverlayState({
    required this.pageNumber,
    required this.title,
    required this.position,
    this.size,
  });

  final int pageNumber;
  final String title;
  final Offset position;
  final Size? size;

  _OverlayState copyWith({
    int? pageNumber,
    String? title,
    Offset? position,
    Size? size,
  }) {
    return _OverlayState(
      pageNumber: pageNumber ?? this.pageNumber,
      title: title ?? this.title,
      position: position ?? this.position,
      size: size ?? this.size,
    );
  }
}
