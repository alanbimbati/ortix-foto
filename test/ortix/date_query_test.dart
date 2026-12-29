import 'package:aves/model/filters/date.dart';
import 'package:aves/ortix/date_query.dart';
import 'package:test/test.dart';

const mesi = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];

void main() {
  String leggi(String q, {bool due = false}) => parseDateQuery(q, monthNames: mesi, bothOrders: due).map((f) {
    final d = f.date!;
    return '${f.level.name} ${d.year}-${d.month}-${d.day}';
  }).join(' | ');

  test('anno, mese e giorno', () {
    expect(leggi('2023'), 'y 2023-1-1');
    expect(leggi(' maggio 2023 '), 'ym 2023-5-1');
    expect(leggi('MAG 2023'), 'ym 2023-5-1');
    expect(leggi('05/2023'), 'ym 2023-5-1');
    expect(leggi('2023-05'), 'ym 2023-5-1');
    expect(leggi('12/5/2023'), 'ymd 2023-5-12');
    expect(leggi('2023-05-12'), 'ymd 2023-5-12');
    expect(leggi('12 maggio 2023'), 'ymd 2023-5-12');
    expect(leggi('25 dicembre'), 'md 2000-12-25');
    expect(leggi('29/2'), 'md 2000-2-29');
  });

  test('ordine americano solo se richiesto o se è l\'unico possibile', () {
    expect(leggi('5/6/2023'), 'ymd 2023-6-5');
    expect(leggi('5/6/2023', due: true), 'ymd 2023-6-5 | ymd 2023-5-6');
    expect(leggi('5/25/2023'), 'ymd 2023-5-25');
  });

  test('ciò che non è una data non produce filtri', () {
    for (final q in ['', 'ma', 'mare', '12', '20232023', '31/2/2023', '13/2023', '0/2023', 'praga 2023', '2023 05 12 3', '99/99']) {
      expect(leggi(q), '', reason: q);
    }
  });

  test('il filtro sopravvive al salvataggio', () {
    final f = parseDateQuery('maggio 2023', monthNames: mesi).single;
    expect(DateFilter.fromMap(f.toJsonMap()), f);
  });
}
