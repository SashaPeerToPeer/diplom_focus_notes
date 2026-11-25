import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'default_templates.dart';
import 'fake_notes_defaults.dart';
import 'trick_logic.dart';

/// Элемент списка в настройках: шаблон или комбо из шаблонов.
/// [selected] — включён для показа.
sealed class TemplateEntry {
  TemplateEntry({this.selected = false});

  bool selected;

  Map<String, dynamic> toJson();

  /// Копия (для кнопки «Копировать»); не выбрана.
  TemplateEntry copy();

  static TemplateEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.cast<String, dynamic>();
    if (map['type'] == 'combo') return TemplateCombo.fromJson(map);
    return SettingsTemplate.fromJson(map);
  }
}

class SettingsTemplate extends TemplateEntry {
  String item;
  String title;
  List<String> list;

  SettingsTemplate(this.item, this.title, this.list, {super.selected});

  /// Стабильный ключ — так раньше хранился выбор (для переноса данных).
  String get key => '$item|$title';

  /// JSON, чтобы запятые в предмете, названии и пунктах списка
  /// не ломали сохранение.
  String encode() => jsonEncode({'item': item, 'title': title, 'list': list});

  @override
  Map<String, dynamic> toJson() =>
      {'type': 'template', 'item': item, 'title': title, 'list': list, 'selected': selected};

  static SettingsTemplate fromJson(Map<String, dynamic> map) => SettingsTemplate(
        map['item'] as String? ?? '',
        map['title'] as String? ?? '',
        (map['list'] as List<dynamic>? ?? const []).map((e) => '$e').toList(),
        selected: map['selected'] == true,
      );

  @override
  SettingsTemplate copy({String? title}) => SettingsTemplate(item, title ?? this.title, List.of(list));

  /// Читает и JSON, и старый формат «item,title,пункт,пункт,...».
  static SettingsTemplate decode(String data) {
    if (data.startsWith('{')) {
      try {
        return fromJson(jsonDecode(data) as Map<String, dynamic>)..selected = false;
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

/// Комбо — несколько шаблонов вместе. В показе, если комбо включено, его
/// шаблоны становятся заметками по порядку — как будто их включили по
/// одному. Название и описание видны только в настройках.
class TemplateCombo extends TemplateEntry {
  TemplateCombo({required this.title, this.description = '', required this.templates, super.selected});

  String title;
  String description;

  /// Шаблоны внутри комбо, в порядке заметок. Не меньше двух.
  List<SettingsTemplate> templates;

  @override
  Map<String, dynamic> toJson() => {
        'type': 'combo',
        'title': title,
        'description': description,
        'selected': selected,
        'templates': [for (final t in templates) (t.toJson()..remove('selected'))],
      };

  static TemplateCombo fromJson(Map<String, dynamic> map) => TemplateCombo(
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        selected: map['selected'] == true,
        templates: [
          for (final raw in (map['templates'] as List<dynamic>? ?? const []))
            if (raw is Map) SettingsTemplate.fromJson(raw.cast<String, dynamic>())..selected = false,
        ],
      );

  @override
  TemplateCombo copy({String? title}) => TemplateCombo(
        title: title ?? this.title,
        description: description,
        templates: [for (final t in templates) t.copy()],
      );
}

/// Заметка из шаблона в показе: сам шаблон и комбо, из которого он
/// (null — включён отдельно).
typedef SelectedNote = ({SettingsTemplate template, TemplateCombo? combo});

class AppSettings {
  // ───────── Templates ─────────
  /// Шаблоны и комбо в порядке, заданном в настройках.
  List<TemplateEntry> entries = [];

  /// Отдельные шаблоны (не в комбо).
  List<SettingsTemplate> get templates => entries.whereType<SettingsTemplate>().toList();

  /// Заметки из шаблонов для показа, по порядку списка: включённый шаблон
  /// — одна заметка, включённое комбо — все его шаблоны подряд.
  List<SelectedNote> get selectedNotes => [
        for (final e in entries)
          if (e.selected)
            ...switch (e) {
              SettingsTemplate t => [(template: t, combo: null)],
              TemplateCombo c => [for (final t in c.templates) (template: t, combo: c)],
            },
      ];

  /// Шаблоны для показа по порядку (первые два — закреплённые заметки).
  List<SettingsTemplate> get selectedTemplates => [for (final n in selectedNotes) n.template];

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
  // Старый формат (до комбо): только читается для переноса.
  static const String _kTemplatesKey = 'templates';
  static const String _kSelectedTemplateKeys = 'templates_selected_keys';
  // Шаблоны и комбо одним списком (JSON).
  static const String _kEntriesKey = 'template_entries_v1';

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
    final entriesJson = prefs.getString(_kEntriesKey);
    final List<String>? oldTemplates = prefs.getStringList(_kTemplatesKey);

    if (entriesJson != null) {
      entries = _decodeEntries(entriesJson);
    } else if (oldTemplates != null) {
      // Перенос из старого формата: шаблоны + выбор по ключам.
      final selectedKeys = prefs.getStringList(_kSelectedTemplateKeys) ?? <String>[];
      entries = [
        for (final data in oldTemplates)
          SettingsTemplate.decode(data)..selected = selectedKeys.contains(SettingsTemplate.decode(data).key),
      ];
      await saveTemplates();
    } else {
      // Первый запуск: создаём шаблоны по умолчанию, сразу выбранные,
      // и сохраняем — чтобы после переустановки не заводить их заново.
      // Если пользователь потом удалит все шаблоны, сохранится пустой
      // список, и шаблоны по умолчанию сами не вернутся.
      entries = [
        for (final d in kDefaultTemplates)
          SettingsTemplate(d.item, d.title, List<String>.of(d.list), selected: true),
      ];
      await saveTemplates();
    }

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
  // Templates save
  // ─────────────────────────────────────────────
  /// Сохраняет шаблоны и комбо (порядок, выбор, содержимое).
  Future<void> saveTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kEntriesKey, jsonEncode([for (final e in entries) e.toJson()]));
  }

  static List<TemplateEntry> _decodeEntries(String json) {
    try {
      final raw = jsonDecode(json);
      if (raw is! List) return [];
      return [
        for (final item in raw)
          if (TemplateEntry.fromJson(item) case final e?)
            // Комбо без шаблонов не бывает; из одного — просто шаблон.
            if (e is TemplateCombo && e.templates.length < 2)
              ...e.templates
            else
              e,
      ];
    } on FormatException {
      return [];
    }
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
