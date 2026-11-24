import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:untitled1/app_settings.dart';
import 'package:untitled1/default_templates.dart';
import 'package:untitled1/fake_notes_defaults.dart';

void main() {
  group('шаблоны по умолчанию', () {
    test('«100 продуктов» и «100 актеров»', () {
      expect(kDefaultTemplates.map((t) => t.title), ['100 продуктов', '100 актеров']);
    });

    for (final t in kDefaultTemplates) {
      test('«${t.title}»: 100 разных пунктов без подставляемого предмета', () {
        expect(t.list.length, 100);
        expect(t.list.toSet().length, 100, reason: 'повторы в списке');
        expect(t.list.any((x) => x.trim().isEmpty), isFalse);
        expect(t.list.any((x) => x.toLowerCase().contains(t.item.toLowerCase())), isFalse,
            reason: 'предмет «${t.item}» не должен встречаться в списке');
      });
    }

    test('первый пункт продуктов — «Пиво», как в эталонном скриншоте', () {
      expect(kDefaultTemplates.first.list.first, 'Пиво');
    });
  });

  group('базовые фейковые заметки', () {
    test('уникальные id и непустые заголовки', () {
      expect(kBaseFakeNotes.map((n) => n.id).toSet().length, kBaseFakeNotes.length);
      expect(kBaseFakeNotes.every((n) => n.title.trim().isNotEmpty && n.list.isNotEmpty), isTrue);
    });

    test('настоящие даты и не позже 24.11.2026', () {
      for (final n in kBaseFakeNotes) {
        final d = DateTime(n.year, n.month, n.day);
        expect((d.year, d.month, d.day), (n.year, n.month, n.day), reason: '${n.id}: несуществующая дата');
        expect(d.isAfter(DateTime(2026, 11, 24)), isFalse, reason: '${n.id}: дата в будущем');
      }
    });

    test('нет подставляемых предметов шаблонов', () {
      final forced = kDefaultTemplates.map((t) => t.item.toLowerCase()).toList()..add('каприо');
      for (final n in kBaseFakeNotes) {
        final text = [n.title, ...n.list].join(' ').toLowerCase();
        for (final f in forced) {
          expect(text.contains(f), isFalse, reason: '${n.id} содержит «$f»');
        }
      }
    });
  });

  group('первый запуск', () {
    test('шаблоны создаются выбранными и не дублируются при повторной загрузке', () async {
      SharedPreferences.setMockInitialValues({});
      final s = AppSettings();
      await s.ensureLoaded();
      expect(s.templates.map((t) => t.title), ['100 продуктов', '100 актеров']);
      expect(s.selectedTemplates.length, 2);
      expect(s.fakeNotes.length, kBaseFakeNotes.length);

      await s.loadSettings();
      expect(s.templates.length, 2);
      expect(s.selectedTemplates.length, 2);
    });

    test('если пользователь удалил все шаблоны, они сами не возвращаются', () async {
      SharedPreferences.setMockInitialValues({'flutter.templates': <String>[]});
      final s = AppSettings();
      await s.loadSettings();
      expect(s.templates, isEmpty);
    });
  });
}
