import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_settings.dart';

// ─── Стиль как в main.dart (Заметки iOS) ───
const Color _notesAccent = Color(0xFFE5BE20);
const Color _notesScaffoldGray = Color(0xFFF5F5F7);

String _notesCount(int n) {
  if (n % 10 == 1 && n % 100 != 11) return '$n заметка';
  if (n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 10 || n % 100 >= 20)) return '$n заметки';
  return '$n заметок';
}

class _NoteItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NoteItem({required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return CupertinoListTile.notched(
      title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel), maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: onTap,
    );
  }
}

class _NotesBottomBar extends StatelessWidget {
  final int count;

  const _NotesBottomBar({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _notesScaffoldGray,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const SizedBox(width: 44),
              Expanded(child: Center(child: Text(_notesCount(count), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: CupertinoColors.tertiaryLabel)))),
              SizedBox(width: 44, height: 44, child: CupertinoButton(padding: EdgeInsets.zero, minSize: 0, onPressed: () {}, child: Icon(CupertinoIcons.create, color: _notesAccent, size: 28))),
            ],
          ),
        ),
      ),
    );
  }
}

/// Список заметок: дизайн main.dart (Cupertino), данные из 1.dart (фейкові + myList/шаблони).
class NotesScreen extends StatefulWidget {
  final List<List<String>> myList;

  NotesScreen({required this.myList});

  @override
  _NotesScreenState createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final AppSettings appSettings = AppSettings();
  bool _pinnedExpanded = true;

  void openNoteDetailScreen(BuildContext context, String noteTitle, List<String> list) {
    Navigator.of(context).push(CupertinoPageRoute(
      builder: (context) => NoteDetailScreen(noteTitle: noteTitle, myList: list),
    ));
  }

  @override
  Widget build(BuildContext context) {
    // Закрепленные заметки: первая - "Купити води", затем шаблоны на 2 и 3 место
    final List<Widget> pinned = [
      _NoteItem(
        title: 'Купити води',
        subtitle: '11.06.24 Купити води',
        onTap: () => openNoteDetailScreen(context, 'Купити води', ['Купити води']),
      ),
    ];

    // Добавляем шаблоны на 2 и 3 место в закрепленные
    for (int index = 0; index < appSettings.selectedTemplates.length && index < 2; index++) {
      final template = appSettings.selectedTemplates[index];
      final List<String> zametkiList = widget.myList[index];
      pinned.add(_NoteItem(
        title: template.title,
        subtitle: '10.06.24 ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
        onTap: () => openNoteDetailScreen(context, template.title, zametkiList),
      ));
    }

    // Остальные шаблоны (если больше 2) - для января 2026 (предпоследняя позиция)
    List<Widget> januaryNotes = [];
    if (appSettings.selectedTemplates.length > 2) {
      for (int index = 2; index < appSettings.selectedTemplates.length; index++) {
        final template = appSettings.selectedTemplates[index];
        final List<String> zametkiList = widget.myList[index];
        januaryNotes.add(_NoteItem(
          title: template.title,
          subtitle: '10.01.26 ${zametkiList.isNotEmpty ? zametkiList[0] : ''}',
          onTap: () => openNoteDetailScreen(context, template.title, zametkiList),
        ));
      }
    }

    // 2026 - только Январь как отдельная секция месяца
    final jan2026 = <Widget>[
      _NoteItem(
        title: 'Новые идеи',
        subtitle: '05.01.26 Планы на год',
        onTap: () => openNoteDetailScreen(context, 'Новые идеи', ['Планы на год', 'Развитие проекта', 'Личные цели']),
      ),
      _NoteItem(
        title: 'Встреча',
        subtitle: '12.01.26 Обсуждение проекта',
        onTap: () => openNoteDetailScreen(context, 'Встреча', ['Обсуждение проекта', 'Повестка дня', 'Участники']),
      ),
    ];
    // Добавляем шаблоны перед последней заметкой (предпоследняя позиция)
    if (januaryNotes.isNotEmpty && jan2026.length > 1) {
      for (int i = januaryNotes.length - 1; i >= 0; i--) {
        jan2026.insert(jan2026.length - 1, januaryNotes[i]);
      }
    } else if (januaryNotes.isNotEmpty) {
      jan2026.addAll(januaryNotes);
    }
    jan2026.add(
      _NoteItem(
        title: 'Заметка',
        subtitle: '15.01.26 Важная информация',
        onTap: () => openNoteDetailScreen(context, 'Заметка', ['Важная информация', 'Детали', 'Дополнительно']),
      ),
    );
    
    // 2025 - одним блоком без разделения по месяцам
    final y2025 = <Widget>[
      _NoteItem(
        title: 'План на день',
        subtitle: '15.03.25 Задачи',
        onTap: () => openNoteDetailScreen(context, 'План на день', ['Задача 1', 'Задача 2', 'Задача 3']),
      ),
      _NoteItem(
        title: 'Рецепт',
        subtitle: '20.05.25 Торт',
        onTap: () => openNoteDetailScreen(context, 'Рецепт', ['Ингредиенты', 'Инструкции', 'Время приготовления']),
      ),
      _NoteItem(
        title: 'Покупки',
        subtitle: '10.08.25 Список',
        onTap: () => openNoteDetailScreen(context, 'Покупки', ['Молоко', 'Хлеб', 'Яйца']),
      ),
    ];
    
    // 2024 - одним блоком без разделения по месяцам
    final y2024 = <Widget>[
      _NoteItem(
        title: 'Идеи проекта',
        subtitle: '05.02.24 Разработка',
        onTap: () => openNoteDetailScreen(context, 'Идеи проекта', ['Концепция', 'Технологии', 'Сроки']),
      ),
      _NoteItem(
        title: 'Встреча с командой',
        subtitle: '15.04.24 Обсуждение',
        onTap: () => openNoteDetailScreen(context, 'Встреча с командой', ['Повестка', 'Участники', 'Решения']),
      ),
      _NoteItem(
        title: 'Закупка',
        subtitle: '10.06.24 Молоко',
        onTap: () => openNoteDetailScreen(context, 'Закупка', ['Молоко']),
      ),
      _NoteItem(
        title: 'Личные дела',
        subtitle: '22.09.24 Заметки',
        onTap: () => openNoteDetailScreen(context, 'Личные дела', ['Дело 1', 'Дело 2']),
      ),
    ];
    
    // 2023 - одним блоком без разделения по месяцам
    final y2023 = <Widget>[
      _NoteItem(
        title: 'Архив',
        subtitle: '10.11.23 Старые заметки',
        onTap: () => openNoteDetailScreen(context, 'Архив', ['Заметка 1', 'Заметка 2', 'Заметка 3']),
      ),
      _NoteItem(
        title: 'Планы',
        subtitle: '25.12.23 На будущее',
        onTap: () => openNoteDetailScreen(context, 'Планы', ['План 1', 'План 2']),
      ),
    ];

    // Подсчет общего количества заметок
    int totalCount = pinned.length;
    totalCount += jan2026.length;
    totalCount += y2025.length;
    totalCount += y2024.length;
    totalCount += y2023.length;

    return CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: _notesAccent,
        scaffoldBackgroundColor: _notesScaffoldGray,
        barBackgroundColor: _notesScaffoldGray,
        textTheme: CupertinoTextThemeData(
          navTitleTextStyle: const TextStyle(
            inherit: false,
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Color(0xff000000),
          ),
          navLargeTitleTextStyle: const TextStyle(
            inherit: false,
            fontSize: 40,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.37,
            color: Color(0xff000000),
          ),
          navActionTextStyle: TextStyle(
            inherit: false,
            fontSize: 17,
            color: _notesAccent,
          ),
        ),
      ),
      child: CupertinoPageScaffold(
        backgroundColor: _notesScaffoldGray,
        child: CustomScrollView(
          slivers: [
            CupertinoSliverNavigationBar(
              backgroundColor: _notesScaffoldGray,
              border: null,
              stretch: true,
              largeTitle: const Text('Заметки'),
              trailing: CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {},
                child: Icon(
                  CupertinoIcons.ellipsis_circle,
                  size: 30,
                  color: _notesAccent,
                ),
              ),
            ),
            CupertinoSliverRefreshControl(onRefresh: () async {}),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: CupertinoSearchTextField(
                  placeholder: 'Поиск',
                  style: const TextStyle(fontSize: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onSubmitted: (query) {},
                  suffixIcon: Icon(CupertinoIcons.mic_fill, color: CupertinoColors.tertiaryLabel, size: 24),
                  suffixMode: OverlayVisibilityMode.always,
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildListDelegate(
                <Widget>[
                  // Закреплено с стрелочкой
                  CupertinoListSection.insetGrouped(
                    hasLeading: false,
                    header: GestureDetector(
                      onTap: () {
                        setState(() {
                          _pinnedExpanded = !_pinnedExpanded;
                        });
                      },
                      child: Padding(
                        padding: EdgeInsets.only(left: 0, right: 16, top: 10, bottom: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Закреплено', style: TextStyle(fontSize: 24)),
                            Icon(
                              _pinnedExpanded ? CupertinoIcons.chevron_down : CupertinoIcons.chevron_right,
                              size: 24,
                              color: _notesAccent,
                            ),
                          ],
                        ),
                      ),
                    ),
                    children: _pinnedExpanded ? pinned : <Widget>[],
                  ),
                  // 2026 - только Январь как отдельная секция месяца
                  if (jan2026.isNotEmpty)
                    CupertinoListSection.insetGrouped(
                      hasLeading: false,
                      header: Padding(
                        padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                        child: Text('Январь', style: TextStyle(fontSize: 24)),
                      ),
                      children: jan2026,
                    ),
                  // 2025 - одним блоком без разделения по месяцам
                  CupertinoListSection.insetGrouped(
                    hasLeading: false,
                    header: Padding(
                      padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                      child: Text('2025', style: TextStyle(fontSize: 24)),
                    ),
                    children: y2025,
                  ),
                  // 2024 - одним блоком без разделения по месяцам
                  CupertinoListSection.insetGrouped(
                    hasLeading: false,
                    header: Padding(
                      padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                      child: Text('2024', style: TextStyle(fontSize: 24)),
                    ),
                    children: y2024,
                  ),
                  // 2023 - одним блоком без разделения по месяцам
                  CupertinoListSection.insetGrouped(
                    hasLeading: false,
                    header: Padding(
                      padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                      child: Text('2023', style: TextStyle(fontSize: 24)),
                    ),
                    children: y2023,
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: _NotesBottomBar(count: totalCount),
            ),
          ],
        ),
      ),
    );
  }
}

/// Экран одной заметки: дизайн main.dart (Cupertino), контент — myList как нумерований список.
class NoteDetailScreen extends StatelessWidget {
  final String noteTitle;
  final List<String> myList;

  const NoteDetailScreen({required this.noteTitle, required this.myList});

  @override
  Widget build(BuildContext context) {
    final body = myList.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n');

    return CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: _notesAccent,
        textTheme: CupertinoTextThemeData(
          navActionTextStyle: TextStyle(inherit: false, fontSize: 17, color: _notesAccent),
        ),
      ),
      child: CupertinoPageScaffold(
        backgroundColor: CupertinoColors.systemBackground,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: CupertinoColors.systemBackground,
          previousPageTitle: "Заметки",
          border: null,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {},
                child: Icon(CupertinoIcons.share, size: 26, color: _notesAccent),
              ),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minSize: 0,
                onPressed: () {},
                child: Icon(CupertinoIcons.ellipsis_circle, size: 26, color: _notesAccent),
              ),
            ],
          ),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(noteTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(body, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w400, height: 1.35)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
