import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'default_templates.dart';
import 'fake_notes_defaults.dart';
import 'trick_logic.dart';

class SettingsTemplate {
  String item;
  String title;
  List<String> list;
  bool selected;

  SettingsTemplate(this.item, this.title, this.list, {this.selected = false});

  /// Стабильный ключ, чтобы сохранять выбор selected отдельно
  String get key => '$item|$title';

  /// JSON, чтобы запятые в предмете, названии и пунктах списка
  /// не ломали сохранение.
  String encode() => jsonEncode({'item': item, 'title': title, 'list': list});

  /// Читает и JSON, и старый формат «item,title,пункт,пункт,...».
  static SettingsTemplate decode(String data) {
    if (data.startsWith('{')) {
      try {
        final map = jsonDecode(data) as Map<String, dynamic>;
        return SettingsTemplate(
          map['item'] as String? ?? '',
          map['title'] as String? ?? '',
          (map['list'] as List<dynamic>? ?? const []).map((e) => '$e').toList(),
        );
      } on FormatException {
        // не JSON — читаем как старый формат ниже
      }
    }
    final parts = data.split(',');
    return SettingsTemplate(
      parts.isNotEmpty ? parts[0] : '',
      parts.length > 1 ? parts[1] : '',
      parts.length > 2 ? parts.sublist(2) : <String>[],
    );
  }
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

  // v3: новый набор базовых фейковых заметок (24.11.2026). Старые данные
  // под ключами v2 не удаляются, а просто больше не читаются — иначе
  // старые заглушки смешались бы с новыми заметками.
  static const String _kFakeNotesKey = 'fake_notes_v3';
  static const String _kCurrentYearKey = 'fake_current_year';
  static const String _kDeletedBaseFakeIdsKey = 'fake_notes_deleted_base_ids_v3';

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
        final t = SettingsTemplate.decode(data);
        if (storedSelectedKeys.contains(t.key)) {
          t.selected = true;
        }
        return t;
      }).toList();
    } else {
      // Первый запуск: создаём шаблоны по умолчанию, сразу выбранные,
      // и сохраняем — чтобы после переустановки не заводить их заново.
      // Если пользователь потом удалит все шаблоны, сохранится пустой
      // список, и шаблоны по умолчанию сами не вернутся.
      templates = [
        for (final d in kDefaultTemplates)
          SettingsTemplate(d.item, d.title, List<String>.of(d.list), selected: true),
      ];
      await prefs.setStringList(_kTemplatesKey, templates.map((t) => t.encode()).toList());
      await prefs.setStringList(_kSelectedTemplateKeys, templates.map((t) => t.key).toList());
    }

    selectedTemplates = templates.where((t) => t.selected).toList();

    // ───────── Fake notes load ─────────
    final stored = prefs.getStringList(_kFakeNotesKey);

    if (stored == null || stored.isEmpty) {
      // Если впервые/пусто — ставим базовые, но НЕ добавляем те, что пользователь ранее удалял
      fakeNotes = kBaseFakeNotes
          .where((n) => !_deletedBaseFakeIds.contains(n.id))
          .map(_copyOfBase)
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
          fakeNotes.add(_copyOfBase(base));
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

    await prefs.setStringList(_kTemplatesKey, templates.map((t) => t.encode()).toList());

    // отдельно сохраняем выбранные ключи
    final selectedKeys = templates.where((t) => t.selected).map((t) => t.key).toList();
    await prefs.setStringList(_kSelectedTemplateKeys, selectedKeys);

    selectedTemplates = templates.where((t) => t.selected).toList();

    if (fromWhat != "main") return;

    final warnings = templateWarnings(selectedTemplates);
    if (warnings.isEmpty || !context.mounted) return;

    showCupertinoDialog(
      context: context,
      builder: (context) {
        return CupertinoAlertDialog(
          title: const Text('Предупреждение'),
          content: Text(warnings.join('\n\n')),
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

  /// Проблемы выбранных шаблонов, которые могут сорвать показ.
  static List<String> templateWarnings(List<SettingsTemplate> selected) {
    if (selected.isEmpty) {
      return ['Не выбран ни один шаблон. Будут показаны только фейковые заметки.'];
    }

    final warnings = <String>[];

    final firstLength = selected.first.list.length;
    final differs = selected.where((t) => t.list.length != firstLength).toList();
    if (differs.isNotEmpty) {
      warnings.add(
        'Длина списка «${differs.first.title}» отличается от «${selected.first.title}». '
        'Выберите шаблоны с одинаковой длиной списков.',
      );
    }

    final short = selected.where((t) => t.list.length < kMaxSpectatorNumber).toList();
    if (short.isNotEmpty) {
      final names = short.map((t) => '«${t.title}» (${t.list.length})').join(', ');
      warnings.add(
        'В списках меньше $kMaxSpectatorNumber пунктов: $names. '
        'Если зритель назовёт число больше длины списка, предмет встанет на последнее место.',
      );
    }

    return warnings;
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

    fakeNotes = kBaseFakeNotes.map(_copyOfBase).toList();

    await _saveFakeNotesOnly();
  }

  /// Копия базовой заметки со своим списком.
  /// Флаг pinned у копии сбрасывается — так было и до рефакторинга.
  static FakeNoteSettings _copyOfBase(FakeNoteSettings n) =>
      n.copyWith(list: List<String>.from(n.list), pinned: false);

  String generateFakeNoteId() => 'user_${DateTime.now().millisecondsSinceEpoch}';
}
