import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart'; //збереження та завантаження налаштувань

class SettingsTemplate {
  String item;
  String title;
  List<String> list;
  bool selected;

  SettingsTemplate(this.item, this.title, this.list, {this.selected = false});
}

class AppSettings {
  List<SettingsTemplate> templates = [];
  List<SettingsTemplate> selectedTemplates = [];

  static final AppSettings _singleton = AppSettings._internal();

  factory AppSettings() {
    return _singleton;
  }

  AppSettings._internal() {
    loadSettings();
  }

  Future<void> loadSettings() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? templatesData = prefs.getStringList('templates');

    if (templatesData != null) {
      templates = templatesData
          .map((data) {
        final List<String> parts = data.split(',');
        final bool selected = false;
        return SettingsTemplate(parts[0], parts[1], parts.sublist(2), selected: selected);
      })
          .toList();
    }
  }

  Future<void> saveSettings(BuildContext context,String FromWhat) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();

    final List<String> templatesData = templates
        .map((template) =>
    '${template.item},${template.title},${template.list.join(',')}')
        .toList();

    await prefs.setStringList('templates', templatesData);

    selectedTemplates = templates.where((template) => template.selected).toList();

    // Перевірка на різну довжину списків вибраних шаблонів
    if (FromWhat == "main"){
      if (selectedTemplates.isNotEmpty) {
        final int firstListLength = selectedTemplates[0].list.length;
        final String firstListTitle = selectedTemplates[0].title;

        for (final template in selectedTemplates) {
          if (template.list.length != firstListLength) {
            // Виводимо діалогове вікно із попередженням, використовуючи переданий context
            showCupertinoDialog(
              context: context,
              builder: (context) {
                return CupertinoAlertDialog(
                  title: Text('Попередження'),
                  content: Text('Довжина списку ${template.item}"${template.title}" відрізняється $firstListTitle. Виберіть шаблони з однаковою довгою списків щоб уникнути помилок'),
                  actions: [
                    CupertinoDialogAction(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      child: Text('OK'),
                    ),
                  ],
                );
              },
            );
            break;
          }
        }
      }
      else{
        showCupertinoDialog(
          context: context,
          builder: (context) {
            return CupertinoAlertDialog(
              title: Text('Попередження'),
              content: Text('Ви не вибрали жодного шаблону. Будуть показані лише фейкові нотатки'),
              actions: [
                CupertinoDialogAction(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text('OK'),
                ),
              ],
            );
          },
        );
      };
    }



  }}

class SettingsScreen extends StatefulWidget {
  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSettings appSettings = AppSettings();

  @override
  void initState() {
    super.initState();
    appSettings.loadSettings().then((_) {
      setState(() {}); // Оновіть стан поточного віджету після завантаження установок
    });

    // Завантаження налаштувань під час ініціалізації
  }


  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text("Налаштування"),
        backgroundColor: CupertinoColors.systemGreen,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                for (int i = 0; i < appSettings.templates.length; i++)
                  Container(
                    margin: EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: appSettings.templates[i].selected ? CupertinoColors.systemGreen.withOpacity(0.3) : CupertinoColors.systemGrey6,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CupertinoListTile(
                      title: Text(appSettings.templates[i].item),
                      subtitle: Text(appSettings.templates[i].title),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: () {
                              editTemplate(i);
                            },
                            child: Icon(CupertinoIcons.pencil, color: CupertinoColors.activeBlue),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: () {
                              deleteTemplate(i);
                            },
                            child: Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
                          ),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          appSettings.templates[i].selected = !appSettings.templates[i].selected;
                        });
                      },
                    ),
                  ),
                CupertinoButton.filled(
                  onPressed: () {
                    addTemplate();
                  },
                  child: Text("Додати шаблон"),
                ),
                SizedBox(height: 16),
                CupertinoButton.filled(
                  onPressed: () {
                    appSettings.saveSettings(context,"main");
                    setState(() {
                      appSettings.selectedTemplates.forEach((template) {
                        print('Selected Template: ${template.item}, ${template.title}, ${template.list}');
                      });

                    });
                  },
                  child: Text("Зберегти"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void addTemplate() async {
    final updated = await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => TemplateAddScreen(appSettings),
      ),
    );

    if (updated == true) {
      setState(() {
      });
    }
  }

  void editTemplate(int index) async {
    final itemController = TextEditingController(text: appSettings.templates[index].item);
    final titleController = TextEditingController(text: appSettings.templates[index].title);
    final listController = TextEditingController(text: appSettings.templates[index].list.join('\n'));

    final updated = await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) => TemplateEditScreen(appSettings, index, itemController, titleController, listController),
      ),
    );

    if (updated == true) {
      setState(() {
        appSettings.selectedTemplates.forEach((template) {
          print('Selected Template: ${template.item}, ${template.title}, ${template.list}');
        });
      });
    }
  }

  void deleteTemplate(int index) {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text("Видалити шаблон"),
          content: Text("Ви впевнені, що хочете видалити ${appSettings.templates[index].title}?"),
          actions: [
            CupertinoDialogAction(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text("Відміна"),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () {
                appSettings.templates.removeAt(index);
                appSettings.saveSettings(context,"delete");
                Navigator.of(context).pop();
                setState(() {});
              },
              child: Text("Видалити"),
            ),
          ],
        );
      },
    );
  }
}

class TemplateAddScreen extends StatefulWidget {
  final AppSettings appSettings;

  TemplateAddScreen(this.appSettings);

  @override
  _TemplateAddScreenState createState() => _TemplateAddScreenState();
}

class _TemplateAddScreenState extends State<TemplateAddScreen> {
  final TextEditingController itemController = TextEditingController();
  final TextEditingController titleController = TextEditingController();
  final TextEditingController listController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text("Додати шаблон"),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              CupertinoTextField(
                controller: titleController,
                placeholder: "Назва нотатки",
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoTextField(
                controller: itemController,
                placeholder: "Предмет",
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoTextField(
                controller: listController,
                placeholder: "Список (введіть значення, розділяючи символом перенесення рядка)",
                maxLines: null,
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoButton.filled(
                onPressed: () {
                  saveTemplate();
                },
                child: Text("Зберегти"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void saveTemplate() {
    final newTemplate = SettingsTemplate(
      itemController.text,
      titleController.text,
      listController.text.split('\n'),
    );
    widget.appSettings.templates.add(newTemplate);
    widget.appSettings.saveSettings(context,"add");
    Navigator.of(context).pop(true);
  }
}

class TemplateEditScreen extends StatefulWidget {
  final AppSettings appSettings;
  final int templateIndex;
  final TextEditingController itemController;
  final TextEditingController titleController;
  final TextEditingController listController;

  TemplateEditScreen(this.appSettings, this.templateIndex, this.itemController, this.titleController, this.listController);

  @override
  _TemplateEditScreenState createState() => _TemplateEditScreenState();
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text("Редагувати шаблон"),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: () {
            deleteTemplate();
          },
          child: Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              CupertinoTextField(
                controller: widget.titleController,
                placeholder: "Назва нотатки",
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoTextField(
                controller: widget.itemController,
                placeholder: "Предмет",
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoTextField(
                controller: widget.listController,
                placeholder: "Список (введіть значення, розділяючи символом перенесення рядка)",
                maxLines: null,
                padding: EdgeInsets.all(12),
              ),
              SizedBox(height: 16),
              CupertinoButton.filled(
                onPressed: () {
                  saveTemplate();
                },
                child: Text("Зберегти"),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void saveTemplate() {
    final updatedTemplate = SettingsTemplate(
      widget.itemController.text,
      widget.titleController.text,
      widget.listController.text.split('\n'),
      selected: widget.appSettings.templates[widget.templateIndex].selected,
    );
    widget.appSettings.templates[widget.templateIndex] = updatedTemplate;
    widget.appSettings.saveSettings(context,"edit");
    Navigator.of(context).pop(true);
  }

  void deleteTemplate() {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: Text("Видалити шаблон"),
          content: Text("Ви впевнені, що хочете видалити цей шаблон?"),
          actions: [
            CupertinoDialogAction(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text("Вiдмiна"),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () {
                widget.appSettings.templates.removeAt(widget.templateIndex);
                widget.appSettings.saveSettings(context,"delete");
                Navigator.of(context).pop();
                Navigator.of(context).pop(true);
              },
              child: Text("Видалити"),
            ),
          ],
        );
      },
    );
  }
}

void main() {
  runApp(CupertinoApp(
    home: SettingsScreen(),
  ));
}
