import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sanglimsoft_design/sanglimsoft_design.dart';

import '../../core/app_info.dart';
import '../../core/l10n.dart';
import '../../core/text_prompt.dart';
import '../../data/board_store.dart';
import '../../render/frame_thumbnail.dart';
import '../editor/editor_controller.dart';
import '../editor/editor_page.dart';
import '../settings/settings_page.dart';
import 'new_board_dialog.dart';

/// The list of boards.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _opening = false;

  Future<void> _guard(Future<void> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.tr(
      'Something went wrong with this board.',
      '보드를 처리하지 못했습니다.',
    );
    try {
      await action();
    } on Exception {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } on TypeError {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    if (mounted) ref.invalidate(boardListProvider);
  }

  Future<void> _open(String id, String name) async {
    if (_opening) return;
    _opening = true;
    await _guard(() async {
      final store = await ref.read(boardStoreProvider.future);
      final board = await store.load(id);
      if (!mounted) return;
      final session = BoardSession(
        id: id,
        name: name,
        board: board,
        store: store,
      );
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => EditorPage(session: session)),
      );
    });
    _opening = false;
  }

  Future<void> _create() async {
    final count = ref.read(boardListProvider).value?.length ?? 0;
    final request = await showDialog<NewBoard>(
      context: context,
      builder: (context) => NewBoardDialog(
        suggestedName: context.tr('Board ${count + 1}', '보드 ${count + 1}'),
      ),
    );
    if (request == null || !mounted) return;
    String? id;
    await _guard(() async {
      final store = await ref.read(boardStoreProvider.future);
      id = await store.create(request.name, request.width, request.height);
    });
    if (id != null && mounted) await _open(id!, request.name);
  }

  Future<void> _rename(BoardSummary board) async {
    final name = await promptText(
      context,
      title: context.tr('Rename board', '보드 이름 바꾸기'),
      initial: board.name,
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    await _guard(() async {
      final store = await ref.read(boardStoreProvider.future);
      await store.rename(board.id, name.trim());
    });
  }

  Future<void> _duplicate(BoardSummary board) async {
    final name = context.tr('${board.name} copy', '${board.name} 사본');
    await _guard(() async {
      final store = await ref.read(boardStoreProvider.future);
      await store.duplicate(board.id, name);
    });
  }

  Future<void> _delete(BoardSummary board) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.tr('Delete this board?', '이 보드를 삭제할까요?')),
        content: Text(board.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.tr('Cancel', '취소')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(context.tr('Delete', '삭제')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _guard(() async {
      final store = await ref.read(boardStoreProvider.future);
      await store.delete(board.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final boards = ref.watch(boardListProvider);
    final latest = boards.value?.firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(AppInfo.nameEn, AppInfo.nameKo)),
        actions: [
          IconButton(
            tooltip: context.tr('Settings', '설정'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
      bottomNavigationBar: ActionDock(
        action: ActionDot(
          icon: Icons.add,
          tooltip: context.tr('New board', '새 보드'),
          onPressed: _create,
        ),
        title: latest == null
            ? context.tr('New board', '새 보드')
            : context.tr('Continue', '이어 그리기'),
        caption: latest?.name,
        onTap: latest == null ? _create : () => _open(latest.id, latest.name),
      ),
      body: switch (boards) {
        AsyncValue(:final value?) when value.isEmpty => Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Text(
              context.tr(
                'No boards yet. Draw frame by frame and play it back.',
                '아직 보드가 없습니다. 한 장씩 그리고 재생해 보세요.',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        AsyncValue(:final value?) => GridView.builder(
          padding: const EdgeInsets.all(SlGap.m),
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 130 + MediaQuery.textScalerOf(context).scale(40),
            crossAxisSpacing: SlGap.s,
            mainAxisSpacing: SlGap.s,
          ),
          itemCount: value.length,
          itemBuilder: (context, i) => _card(value[i]),
        ),
        AsyncValue(hasError: true) => Center(
          child: Text(
            context.tr('Could not read the boards.', '보드를 읽지 못했습니다.'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _card(BoardSummary board) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainer,
      borderRadius: slCorners,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(board.id, board.name),
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(SlGap.s),
                child: Center(
                  child: FrameThumbnail(
                    boardId: board.id,
                    size: Size(board.width.toDouble(), board.height.toDouble()),
                    frame: board.cover,
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          board.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          context.tr(
                            'Frames: ${board.frameCount}',
                            '프레임 ${board.frameCount}장',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<Future<void> Function(BoardSummary)>(
                  onSelected: (action) => action(board),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: _rename,
                      child: Text(context.tr('Rename', '이름 바꾸기')),
                    ),
                    PopupMenuItem(
                      value: _duplicate,
                      child: Text(context.tr('Duplicate', '복제')),
                    ),
                    PopupMenuItem(
                      value: _delete,
                      child: Text(context.tr('Delete', '삭제')),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
