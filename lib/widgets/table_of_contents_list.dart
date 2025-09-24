import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contents_entry.dart';
import '../providers/pdf_provider.dart';
import '../screens/page_content_screen.dart';

class TableOfContentsList extends ConsumerStatefulWidget {
  const TableOfContentsList({super.key});

  @override
  ConsumerState<TableOfContentsList> createState() =>
      _TableOfContentsListState();
}

class _TableOfContentsListState extends ConsumerState<TableOfContentsList> {
  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(contentsProvider);
    final hasContents = ref.watch(hasContentsProvider);

    if (!hasContents) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.description, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'PDF 파일을 업로드하면\n목차가 여기에 표시됩니다',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    final tree = _buildTree(entries);

    return Card(
      elevation: 4,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade600,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.list, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  '목차 (총 ${entries.length}개)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children:
                  tree.map((node) => _buildNode(context, node, 0)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  List<_TocNode> _buildTree(List<ContentsEntry> entries) {
    final List<_TocNode> roots = [];
    final Map<int, _TocNode> levelMap = {};

    for (final entry in entries) {
      final node = _TocNode(entry);
      final level = entry.level <= 0 ? 1 : entry.level;

      // remove deeper levels
      final removeLevels = <int>[];
      for (final lvl in levelMap.keys) {
        if (lvl >= level) {
          removeLevels.add(lvl);
        }
      }
      for (final lvl in removeLevels) {
        levelMap.remove(lvl);
      }

      _TocNode? parent;
      for (int idx = level - 1; idx >= 1; idx--) {
        if (levelMap.containsKey(idx)) {
          parent = levelMap[idx];
          break;
        }
      }

      if (parent == null) {
        roots.add(node);
      } else {
        parent.children.add(node);
      }

      levelMap[level] = node;
    }

    return roots;
  }

  Widget _buildNode(BuildContext context, _TocNode node, int depth) {
    final entry = node.entry;
    final hasChildren = node.children.isNotEmpty;
    final titleText =
        entry.chapterNumber != null && entry.chapterNumber!.isNotEmpty
            ? '${entry.chapterNumber!}  ${entry.title}'
            : entry.title;
    final pageLabel = 'p.${entry.pageNumber}';
    final indent = depth * 16.0;

    if (hasChildren) {
      return Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.only(left: indent + 12, right: 12),
          childrenPadding: EdgeInsets.zero,
          title: _NodeTitle(
            title: titleText,
            pageLabel: pageLabel,
            onPageTap: () => _openPageContent(context, entry),
            depth: depth,
          ),
          children: node.children
              .map((child) => _buildNode(context, child, depth + 1))
              .toList(),
        ),
      );
    }

    return ListTile(
      contentPadding: EdgeInsets.only(left: indent + 12, right: 12),
      title: Text(
        titleText,
        style: TextStyle(
          fontSize: depth == 0 ? 15 : 14,
          fontWeight: depth == 0 ? FontWeight.w600 : FontWeight.w500,
          color: Colors.black87,
        ),
      ),
      trailing: _PageChip(
        pageLabel: pageLabel,
        onTap: () => _openPageContent(context, entry),
        dense: true,
      ),
      onTap: () => _openPageContent(context, entry),
    );
  }

  void _openPageContent(BuildContext context, ContentsEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PageContentScreen(
          pageNumber: entry.pageNumber,
          title: entry.title,
        ),
      ),
    );
  }
}

class _TocNode {
  _TocNode(this.entry);

  final ContentsEntry entry;
  final List<_TocNode> children = [];
}

class _NodeTitle extends StatelessWidget {
  const _NodeTitle({
    required this.title,
    required this.pageLabel,
    required this.onPageTap,
    required this.depth,
  });

  final String title;
  final String pageLabel;
  final VoidCallback onPageTap;
  final int depth;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: depth == 0 ? 15 : 14,
              fontWeight: depth == 0 ? FontWeight.w600 : FontWeight.w500,
              color: Colors.black87,
            ),
          ),
        ),
        _PageChip(
          pageLabel: pageLabel,
          onTap: onPageTap,
        ),
      ],
    );
  }
}

class _PageChip extends StatelessWidget {
  const _PageChip({
    required this.pageLabel,
    required this.onTap,
    this.dense = false,
  });

  final String pageLabel;
  final VoidCallback onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 6 : 8,
          vertical: dense ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade100),
        ),
        child: Text(
          pageLabel,
          style: TextStyle(
            fontSize: dense ? 11 : 12,
            fontWeight: FontWeight.bold,
            color: Colors.blue.shade700,
          ),
        ),
      ),
    );
  }
}
