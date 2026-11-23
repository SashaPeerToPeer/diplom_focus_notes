import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_notes_defaults.dart';

class SettingsTemplate {
  String item;
  String title;
  List<String> list;
  bool selected;

  SettingsTemplate(this.item, this.title, this.list, {this.selected = false});

  /// Стабильный ключ, чтобы сохранять выбор selected отдельно
  String get key => '$item|$title';
}

class AppSettings {
  // ───────── Templates ─────────
  List<SettingsTemplate> templates = [];
  List<SettingsTemplate> selectedTemplates = [];

  // ───────── Fake Notes ─────────
  List<FakeNoteSettings> fakeNotes = [];
  int currentFakeYear = DateTime.now().year;

  // “Надгробия” для базовых заметок: что пользователь удалил
  Set<String> _deletedBaseFakeIds = {};

  static final AppSettings _singleton = AppSettings._internal();
  factory AppSettings() => _singleton;

  AppSettings._internal() {
    _initialLoad = loadSettings();
  }

  late final Future<void> _initialLoad;

  /// Завершается, когда первая загрузка настроек из SharedPreferences закончена.
  Future<void> ensureLoaded() => _initialLoad;

  // ───────── SharedPreferences keys ─────────
  static const String _kTemplatesKey = 'templates';
  static const String _kSelectedTemplateKeys = 'templates_selected_keys';

  static const String _kFakeNotesKey = 'fake_notes_v2';
  static const String _kCurrentYearKey = 'fake_current_year';
  static const String _kDeletedBaseFakeIdsKey = 'fake_notes_deleted_base_ids';

  // ─────────────────────────────────────────────
  // Load all settings
  // ─────────────────────────────────────────────
  Future<void> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();

    // current year
    currentFakeYear = prefs.getInt(_kCurrentYearKey) ?? DateTime.now().year;

    // deleted base ids
    _deletedBaseFakeIds = (prefs.getStringList(_kDeletedBaseFakeIdsKey) ?? <String>[]).toSet();

    // ───────── Templates load ─────────
    final storedSelectedKeys = prefs.getStringList(_kSelectedTemplateKeys) ?? <String>[];
    final List<String>? templatesData = prefs.getStringList(_kTemplatesKey);

    if (templatesData != null) {
      templates = templatesData.map((data) {
        final parts = data.split(',');
        final item = parts.isNotEmpty ? parts[0] : '';
        final title = parts.length > 1 ? parts[1] : '';
        final list = parts.length > 2 ? parts.sublist(2) : <String>[];

        final t = SettingsTemplate(item, title, list, selected: false);
        if (storedSelectedKeys.contains(t.key)) {
          t.selected = true;
        }
        return t;
      }).toList();
    } else {
      templates = [];
    }

    selectedTemplates = templates.where((t) => t.selected).toList();

    // ───────── Fake notes load ─────────
    final stored = prefs.getStringList(_kFakeNotesKey);

    if (stored == null || stored.isEmpty) {
      // Если впервые/пусто — ставим базовые, но НЕ добавляем те, что пользователь ранее удалял
      fakeNotes = kBaseFakeNotes
          .where((n) => !_deletedBaseFakeIds.contains(n.id))
          .map(
            (n) => FakeNoteSettings(
          n.id,
          n.title,
          List<String>.from(n.list),
          year: n.year,
          month: n.month,
          day: n.day,
        ),
      )
          .toList();

      await _saveFakeNotesOnly();
    } else {
      // Загружаем сохраненные
      fakeNotes = stored.map((s) => FakeNoteSettings.decode(s)).toList();

      // Merge base ids (но пропускаем удаленные базовые)
      final existingIds = fakeNotes.map((e) => e.id).toSet();
      for (final base in kBaseFakeNotes) {
        if (_deletedBaseFakeIds.contains(base.id)) continue;
        if (!existingIds.contains(base.id)) {
          fakeNotes.add(
            FakeNoteSettings(
              base.id,
              base.title,
              List<String>.from(base.list),
              year: base.year,
              month: base.month,
              day: base.day,
            ),
          );
        }
      }

      await _saveFakeNotesOnly();
    }
  }

  // ─────────────────────────────────────────────
  // Templates save (включая selected)
  // ─────────────────────────────────────────────
  Future<void> saveSettings(BuildContext context, String fromWhat) async {
    final prefs = await SharedPreferences.getInstance();

    // сами шаблоны как раньше
    final templatesData = templates.map((t) => '${t.item},${t.title},${t.list.join(',')}').toList();
    await prefs.setStringList(_kTemplatesKey, templatesData);

    // отдельно сохраняем выбранные ключи
    final selectedKeys = templates.where((t) => t.selected).map((t) => t.key).toList();
    await prefs.setStringList(_kSelectedTemplateKeys, selectedKeys);

    selectedTemplates = templates.where((t) => t.selected).toList();

    // Твоя логика предупреждений (не трогаю)
    if (fromWhat == "main") {
      if (selectedTemplates.isNotEmpty) {
        final int firstListLength = selectedTemplates[0].list.length;
        final String firstListTitle = selectedTemplates[0].title;

        for (final template in selectedTemplates) {
          if (template.list.length != firstListLength) {
            showCupertinoDialog(
              context: context,
              builder: (context) {
                return CupertinoAlertDialog(
                  title: const Text('Попередження'),
                  content: Text(
                    'Довжина списку ${template.item}"${template.title}" відрізняється $firstListTitle. '
                        'Виберіть шаблони з однаковою довгою списків щоб уникнути помилок',
                  ),
                  actions: [
                    CupertinoDialogAction(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('OK'),
                    ),
                  ],
                );
              },
            );
            break;
          }
        }
      } else {
        showCupertinoDialog(
          context: context,
          builder: (context) {
            return CupertinoAlertDialog(
              title: const Text('Попередження'),
              content: const Text('Ви не вибрали жодного шаблону. Будуть показані лише фейкові нотатки'),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      }
    }
  }

  // ─────────────────────────────────────────────
  // Fake Notes API
  // ─────────────────────────────────────────────
  Future<void> setCurrentFakeYear(int year) async {
    currentFakeYear = year;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCurrentYearKey, year);
  }

  Future<void> _saveFakeNotesOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFakeNotesKey, fakeNotes.map((n) => n.encode()).toList());
  }

  Future<void> _saveDeletedBaseIdsOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kDeletedBaseFakeIdsKey, _deletedBaseFakeIds.toList());
  }

  Future<void> addFakeNote(FakeNoteSettings note) async {
    fakeNotes.add(note);
    await _saveFakeNotesOnly();
  }

  Future<void> updateFakeNote(FakeNoteSettings note) async {
    final idx = fakeNotes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      fakeNotes[idx] = note;
    } else {
      fakeNotes.add(note);
    }
    await _saveFakeNotesOnly();
  }

  Future<void> deleteFakeNote(String id) async {
    // если это базовая заметка — запомним, что пользователь её удалил
    final isBase = kBaseFakeNotes.any((b) => b.id == id);
    if (isBase) {
      _deletedBaseFakeIds.add(id);
      await _saveDeletedBaseIdsOnly();
    }

    fakeNotes.removeWhere((n) => n.id == id);
    await _saveFakeNotesOnly();
  }

  Future<void> resetFakeNotesToBase() async {
    // сброс должен вернуть ВСЕ базовые (включая ранее удалённые)
    _deletedBaseFakeIds.clear();
    await _saveDeletedBaseIdsOnly();

    fakeNotes = kBaseFakeNotes
        .map(
          (n) => FakeNoteSettings(
        n.id,
        n.title,
        List<String>.from(n.list),
        year: n.year,
        month: n.month,
        day: n.day,
      ),
    )
        .toList();

    await _saveFakeNotesOnly();
  }

  String generateFakeNoteId() => 'user_${DateTime.now().millisecondsSinceEpoch}';
}
