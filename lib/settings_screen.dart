import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'fake_notes_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  _SettingsScreenState createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSettings appSettings = AppSettings();

  @override
  void initState() {
    super.initState();
    appSettings.loadSettings().then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text("Налаштування"),
        backgroundColor: CupertinoColors.systemGreen,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                // ✅ Панель "Фейковые заметки"
                CupertinoButton(
                  color: CupertinoColors.systemGrey5,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) => FakeNotesSettingsScreen(appSettings),
                      ),
                    );
                    setState(() {});
                  },
                  child: const Text("Фейкові нотатки"),
                ),
                const SizedBox(height: 16),

                // ── Шаблоны ──
                for (int i = 0; i < appSettings.templates.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: appSettings.templates[i].selected
                          ? CupertinoColors.systemGreen.withOpacity(0.3)
                          : CupertinoColors.systemGrey6,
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
                            onPressed: () => editTemplate(i),
                            child: const Icon(CupertinoIcons.pencil, color: CupertinoColors.activeBlue),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 0,
                            onPressed: () => deleteTemplate(i),
                            child: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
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
                  onPressed: addTemplate,
                  child: const Text("Додати шаблон"),
                ),
                const SizedBox(height: 16),
                CupertinoButton.filled(
                  onPressed: () {
                    appSettings.saveSettings(context, "main");
                    setState(() {});
                  },
                  child: const Text("Зберегти"),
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

    if (updated == true) setState(() {});
  }

  void editTemplate(int index) async {
    final itemController = TextEditingController(text: appSettings.templates[index].item);
    final titleController = TextEditingController(text: appSettings.templates[index].title);
    final listController = TextEditingController(text: appSettings.templates[index].list.join('\n'));

    final updated = await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (context) =>
            TemplateEditScreen(appSettings, index, itemController, titleController, listController),
      ),
    );

    if (updated == true) setState(() {});
  }

  void deleteTemplate(int index) {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: const Text("Видалити шаблон"),
          content: Text("Ви впевнені, що хочете видалити ${appSettings.templates[index].title}?"),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Відміна"),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () {
                appSettings.templates.removeAt(index);
                appSettings.saveSettings(context, "delete");
                Navigator.of(context).pop();
                setState(() {});
              },
              child: const Text("Видалити"),
            ),
          ],
        );
      },
    );
  }
}

class TemplateAddScreen extends StatefulWidget {
  final AppSettings appSettings;
  const TemplateAddScreen(this.appSettings, {super.key});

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
      navigationBar: const CupertinoNavigationBar(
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
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: itemController,
                placeholder: "Предмет",
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: listController,
                placeholder: "Список (введіть значення, розділяючи символом перенесення рядка)",
                maxLines: null,
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoButton.filled(
                onPressed: saveTemplate,
                child: const Text("Зберегти"),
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
    widget.appSettings.saveSettings(context, "add");
    Navigator.of(context).pop(true);
  }
}

class TemplateEditScreen extends StatefulWidget {
  final AppSettings appSettings;
  final int templateIndex;
  final TextEditingController itemController;
  final TextEditingController titleController;
  final TextEditingController listController;

  const TemplateEditScreen(
      this.appSettings,
      this.templateIndex,
      this.itemController,
      this.titleController,
      this.listController, {
        super.key,
      });

  @override
  _TemplateEditScreenState createState() => _TemplateEditScreenState();
}

class _TemplateEditScreenState extends State<TemplateEditScreen> {
  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text("Редагувати шаблон"),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          minSize: 0,
          onPressed: deleteTemplate,
          child: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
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
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: widget.itemController,
                placeholder: "Предмет",
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: widget.listController,
                placeholder: "Список (введіть значення, розділяючи символом перенесення рядка)",
                maxLines: null,
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoButton.filled(
                onPressed: saveTemplate,
                child: const Text("Зберегти"),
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
    widget.appSettings.saveSettings(context, "edit");
    Navigator.of(context).pop(true);
  }

  void deleteTemplate() {
    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: const Text("Видалити шаблон"),
          content: const Text("Ви впевнені, що хочете видалити цей шаблон?"),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Вiдмiна"),
            ),
            CupertinoDialogAction(
              isDestructiveAction: true,
              onPressed: () {
                widget.appSettings.templates.removeAt(widget.templateIndex);
                widget.appSettings.saveSettings(context, "delete");
                Navigator.of(context).pop();
                Navigator.of(context).pop(true);
              },
              child: const Text("Видалити"),
            ),
          ],
        );
      },
    );
  }
}
