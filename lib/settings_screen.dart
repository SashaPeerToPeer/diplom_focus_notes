import 'package:flutter/cupertino.dart';

import 'app_settings.dart';
import 'fake_notes_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AppSettings appSettings = AppSettings();

  @override
  void initState() {
    super.initState();
    appSettings.loadSettings().then((_) {
      if (mounted) setState(() {});
    });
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
                CupertinoButton(
                  color: CupertinoColors.systemGrey5,
                  onPressed: () async {
                    await Navigator.of(context).push(
                      CupertinoPageRoute(
                        builder: (_) => FakeNotesSettingsScreen(appSettings),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                  child: const Text("Фейкові нотатки"),
                ),
                const SizedBox(height: 16),

                for (int i = 0; i < appSettings.templates.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: appSettings.templates[i].selected
                          ? CupertinoColors.systemGreen.withValues(alpha: 0.3)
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
                            minimumSize: Size.zero,
                            onPressed: () => _openForm(templateIndex: i),
                            child: const Icon(CupertinoIcons.pencil, color: CupertinoColors.activeBlue),
                          ),
                          CupertinoButton(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            onPressed: () => _deleteTemplate(i),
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
                  onPressed: () => _openForm(),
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

  /// Без [templateIndex] — новый шаблон, с ним — редактирование.
  Future<void> _openForm({int? templateIndex}) async {
    final updated = await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => TemplateFormScreen(appSettings, templateIndex: templateIndex),
      ),
    );
    if (updated == true && mounted) setState(() {});
  }

  void _deleteTemplate(int index) {
    showDeleteTemplateDialog(
      context,
      title: appSettings.templates[index].title,
      onConfirm: () {
        appSettings.templates.removeAt(index);
        appSettings.saveSettings(context, "delete");
        setState(() {});
      },
    );
  }
}

/// Диалог подтверждения удаления шаблона. [onConfirm] вызывается
/// после закрытия диалога.
void showDeleteTemplateDialog(
  BuildContext context, {
  String? title,
  required VoidCallback onConfirm,
}) {
  showCupertinoDialog(
    context: context,
    builder: (dialogContext) {
      return CupertinoAlertDialog(
        title: const Text("Видалити шаблон"),
        content: Text(
          title == null
              ? "Ви впевнені, що хочете видалити цей шаблон?"
              : "Ви впевнені, що хочете видалити $title?",
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text("Відміна"),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onConfirm();
            },
            child: const Text("Видалити"),
          ),
        ],
      );
    },
  );
}

/// Форма шаблона: создание (без [templateIndex]) или редактирование.
class TemplateFormScreen extends StatefulWidget {
  const TemplateFormScreen(this.appSettings, {this.templateIndex, super.key});

  final AppSettings appSettings;
  final int? templateIndex;

  @override
  State<TemplateFormScreen> createState() => _TemplateFormScreenState();
}

class _TemplateFormScreenState extends State<TemplateFormScreen> {
  late final TextEditingController _item;
  late final TextEditingController _title;
  late final TextEditingController _list;

  bool get _isNew => widget.templateIndex == null;

  @override
  void initState() {
    super.initState();
    final template = _isNew ? null : widget.appSettings.templates[widget.templateIndex!];
    _item = TextEditingController(text: template?.item ?? '');
    _title = TextEditingController(text: template?.title ?? '');
    _list = TextEditingController(text: template?.list.join('\n') ?? '');
  }

  @override
  void dispose() {
    _item.dispose();
    _title.dispose();
    _list.dispose();
    super.dispose();
  }

  void _save() {
    final templates = widget.appSettings.templates;
    final updated = SettingsTemplate(
      _item.text,
      _title.text,
      _list.text.split('\n'),
      selected: _isNew ? false : templates[widget.templateIndex!].selected,
    );

    if (_isNew) {
      templates.add(updated);
    } else {
      templates[widget.templateIndex!] = updated;
    }
    widget.appSettings.saveSettings(context, _isNew ? "add" : "edit");
    Navigator.of(context).pop(true);
  }

  void _delete() {
    showDeleteTemplateDialog(
      context,
      onConfirm: () {
        widget.appSettings.templates.removeAt(widget.templateIndex!);
        widget.appSettings.saveSettings(context, "delete");
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text(_isNew ? "Додати шаблон" : "Редагувати шаблон"),
        // Сохранить можно и сверху — не нужно листать длинный список вниз.
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isNew) ...[
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                onPressed: _delete,
                child: const Icon(CupertinoIcons.delete, color: CupertinoColors.destructiveRed),
              ),
              const SizedBox(width: 18),
            ],
            CupertinoButton(
              key: const ValueKey('template-save-top'),
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              onPressed: _save,
              child: const Text("Зберегти", style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              CupertinoTextField(
                controller: _title,
                placeholder: "Назва нотатки",
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: _item,
                placeholder: "Предмет",
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoTextField(
                controller: _list,
                placeholder: "Список (введіть значення, розділяючи символом перенесення рядка)",
                maxLines: null,
                padding: const EdgeInsets.all(12),
              ),
              const SizedBox(height: 16),
              CupertinoButton.filled(
                onPressed: _save,
                child: const Text("Зберегти"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
