import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Полигон испытания дизайна (Cupertino Заметки) — отдельно от основного приложения.
/// Запуск прототипа: `flutter run -t lib/notes_design_prototype.dart`
/// Основное приложение: `lib/main.dart` (обычный `flutter run`)

const Color _notesAccent = Color(0xFFE5BE20);
const Color _notesScaffoldGray = Color(0xFFF5F5F7);

void main() {
  runApp(
    CupertinoTheme(
      data: CupertinoThemeData(
        primaryColor: _notesAccent,
        scaffoldBackgroundColor: _notesScaffoldGray,
        barBackgroundColor: _notesScaffoldGray,
        textTheme: CupertinoTextThemeData(
          navTitleTextStyle: const TextStyle(inherit: false, fontSize: 22, fontWeight: FontWeight.w600, color: Color(0xff000000)),
          navLargeTitleTextStyle: const TextStyle(inherit: false, fontSize: 40, fontWeight: FontWeight.bold, letterSpacing: 0.37, color: Color(0xff000000)),
          navActionTextStyle: TextStyle(inherit: false, fontSize: 17, color: _notesAccent),
        ),
      ),
      child: CupertinoApp(
        theme: CupertinoThemeData(
          primaryColor: CupertinoColors.systemBlue,
          scaffoldBackgroundColor: CupertinoColors.secondarySystemBackground,
        ),
        home: MyHomePage(),
      ),
    ),
  );
}

class MyHomePage extends StatefulWidget {
  @override
  _MyHomePageState createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  bool _pinnedExpanded = true;

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        items: [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.list_bullet),
            label: '7',
          ),
          BottomNavigationBarItem(icon: Icon(null), label: ''),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.camera), label: ''),
          BottomNavigationBarItem(icon: Icon(CupertinoIcons.pencil), label: ''),
        ],
        iconSize: 30,
      ),
      tabBuilder: (context, index) {
        return CupertinoPageScaffold(
          backgroundColor: _notesScaffoldGray,
          child: CustomScrollView(
            slivers: <Widget>[
              CupertinoSliverNavigationBar(
                backgroundColor: _notesScaffoldGray,
                border: null,
                stretch: true,
                leading: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minSize: 0,
                  onPressed: () {},
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.back, color: _notesAccent, size: 30),
                      const SizedBox(width: 4),
                      Text('Назад', style: TextStyle(color: _notesAccent, fontSize: 20)),
                    ],
                  ),
                ),
                largeTitle: const Text('Заметки'),
                trailing: CupertinoButton(
                  padding: EdgeInsets.zero,
                  minSize: 0,
                  onPressed: () {},
                  child: Icon(CupertinoIcons.ellipsis_circle, size: 30, color: _notesAccent),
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
                      children: _pinnedExpanded ? <Widget>[
                        CupertinoListTile.notched(
                          title: Text('100 продуктов', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('01:49 Нет дополнительного текста', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('100 продуктов', '01:49 Нет дополнительного текста'),
                            ));
                          },
                        ),
                        CupertinoListTile.notched(
                          title: Text('100 актеров', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2023 Нет дополнительного текста', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('100 актеров', '20.10.2023 Нет дополнительного текста'),
                            ));
                          },
                        ),
                      ] : <Widget>[],
                    ),
                    // 2025
                    CupertinoListSection.insetGrouped(
                      hasLeading: false,
                      header: Padding(
                        padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                        child: Text('2025', style: TextStyle(fontSize: 24)),
                      ),
                      children: <Widget>[
                        CupertinoListTile.notched(
                          title: Text('крем сыр+', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2025 огурец+', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('крем сыр+', '20.10.2025 огурец+'),
                            ));
                          },
                        ),
                      ],
                    ),
                    // 2024
                    CupertinoListSection.insetGrouped(
                      hasLeading: false,
                      header: Padding(
                        padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                        child: Text('2024', style: TextStyle(fontSize: 24)),
                      ),
                      children: <Widget>[
                        CupertinoListTile.notched(
                          title: Text('крем сыр+', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2024 огурец+', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('крем сыр+', '20.10.2024 огурец+'),
                            ));
                          },
                        ),
                        CupertinoListTile.notched(
                          title: Text('кстати хлопчик зайди тебя это', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2024 Нет дополнительного текста', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('кстати хлопчик зайди тебя это', '20.10.2024 Нет дополнительного текста'),
                            ));
                          },
                        ),
                      ],
                    ),
                    // 2023
                    CupertinoListSection.insetGrouped(
                      hasLeading: false,
                      header: Padding(
                        padding: EdgeInsets.only(left: 0, top: 10, bottom: 6),
                        child: Text('2023', style: TextStyle(fontSize: 24)),
                      ),
                      children: <Widget>[
                        CupertinoListTile.notched(
                          title: Text('крем сыр+', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2023 огурец+', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('крем сыр+', '20.10.2023 огурец+'),
                            ));
                          },
                        ),
                        CupertinoListTile.notched(
                          title: Text('кстати хлопчик зайди тебя это', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                          subtitle: Text('20.10.2023 Нет дополнительного текста', style: TextStyle(fontSize: 17, color: CupertinoColors.secondaryLabel)),
                          onTap: () {
                            Navigator.of(context).push(CupertinoPageRoute(
                              builder: (context) => NoteDetailsPage('кстати хлопчик зайди тебя это', '20.10.2023 Нет дополнительного текста'),
                            ));
                          },
                        ),
                      ],
                    ),
                  ],
                    ),
                  ),
              ],
            ),
          );
      },
    );
  }
}

class NoteDetailsPage extends StatelessWidget {
  final String title;
  final String details;

  NoteDetailsPage(this.title, this.details);

  @override
  Widget build(BuildContext context) {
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
            children: <Widget>[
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
                Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(details, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w400, height: 1.35)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
