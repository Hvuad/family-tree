import 'package:family_tree/data/sample_family.dart';
import 'package:family_tree/kinship/engine.dart';
import 'package:family_tree/kinship/terms.dart';
import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Family f;
  late KinshipEngine e;
  Person byName(String n) => f.people.values.firstWhere((p) => p.name == n);
  Resolved r(String n) => e.resolve(f.me!, byName(n))!;

  setUp(() {
    f = buildSampleFamily();
    e = KinshipEngine(f);
  });

  test('every term key is unique', () {
    expect(kinTerms.length, kinTermList.length);
  });

  final expected = <String, String>{
    'ต้น': 'self',
    'สมชาย': 'F',
    'มาลี': 'M',
    'เฮง': 'F.F',
    'ลั้ง': 'F.M',
    'ฮวด': 'M.F',
    'เกียง': 'M.M',
    'ซุ่ย': 'GGF',
    'เส็ง': 'F.F.yB',
    'สมศักดิ์': 'F.eB',
    'วันดี': 'F.eB.W',
    'สมศรี': 'F.eZ',
    'ประเสริฐ': 'F.eZ.H',
    'สมพงษ์': 'F.yB',
    'จันทร์': 'F.yB.W',
    'สมใจ': 'F.yZ',
    'สมหมาย': 'F.yB',
    'มาลัย': 'M.eZ',
    'วิชัย': 'M.eZ.H',
    'มานพ': 'M.yB',
    'นิด': 'M.yB.W',
    'มยุรี': 'M.yZ',
    'เก่ง': 'cousin.tang.eB',
    'แพร': 'cousin.tang.yZ',
    'บิ๊ก': 'cousin.biao.eB',
    'มิว': 'cousin.biao.yZ',
    'ตั้ม': 'eB',
    'แอน': 'eB.W',
    'ตาล': 'yZ',
    'บอส': 'yZ.H',
    'เพชร': 'B.C',
    'ฝน': 'W',
    'ชัย': 'W.F',
    'พร': 'W.M',
    'ภูมิ': 'S',
    'ใบเตย': 'D',
    'ข้าวฟ่าง': 'S.W',
  };

  for (final entry in expected.entries) {
    test('${entry.key} → ${entry.value}', () {
      expect(r(entry.key).baseKey, entry.value);
    });
  }

  test('Thai terms', () {
    expect(r('สมศักดิ์').term.thai, startsWith('ลุง'));
    expect(r('สมพงษ์').term.thai, startsWith('อา'));
    expect(r('มานพ').term.thai, startsWith('น้า'));
    expect(r('มาลัย').term.thai, startsWith('ป้า'));
  });

  test('birth-order prefixes', () {
    // Father's brothers: สมศักดิ์ 1960, สมชาย 1965, สมพงษ์ 1970.
    expect(r('สมศักดิ์').term.teochew, 'ตั่วแปะ');
    expect(r('สมศักดิ์').term.hanzi, '大伯');
    expect(r('วันดี').term.teochew, 'ตั่วอึ้ม');
    expect(r('สมพงษ์').term.teochew, 'ซาเจ็ก');
    // Half-brother by อากง's second wife counts too: 4th brother.
    expect(r('สมหมาย').term.teochew, 'สี่เจ็ก');
    // Father's sisters: สมศรี 1962, สมใจ 1973.
    expect(r('สมศรี').term.teochew, 'ตั่วโกว');
    expect(r('สมใจ').term.teochew, 'หยี่โกว');
    // Only one brother on mother's side: no prefix.
    expect(r('มานพ').term.teochew, 'อากู๋');
  });

  test("grandfather's second wife is described, not named", () {
    final res = r('ซิว');
    expect(res.isFallback, isTrue);
    expect(res.term.thai, 'ภรรยาของพ่อของพ่อ');
  });

  test('relation description', () {
    expect(r('สมศักดิ์').term.relation, 'พี่ชายของพ่อ');
    expect(r('เก่ง').term.relation, 'ลูกชายของพี่ชายของพ่อ');
  });

  test("wife's younger sister has a term; her husband falls back", () {
    final wifeSis = f.addSibling(byName('ฝน'), 'ฟ้า', Gender.female);
    final res = e.resolve(f.me!, wifeSis)!;
    expect(res.baseKey, 'W.yZ');
    expect(res.term.thai, 'น้องภรรยา');
    expect(res.term.hanzi, '小姨');
    final h = f.addSpouse(wifeSis, 'ฟ้าใส');
    final res2 = e.resolve(f.me!, h)!;
    expect(res2.isFallback, isTrue);
    expect(res2.term.thai, 'สามีของน้องสาวของภรรยา');
  });

  test('json round trip', () {
    final g = Family.fromJson(f.toJson());
    expect(g.people.length, f.people.length);
    expect(KinshipEngine(g).resolve(g.me!, g.people.values
            .firstWhere((p) => p.name == 'สมศักดิ์'))!
        .baseKey, 'F.eB');
  });
}
