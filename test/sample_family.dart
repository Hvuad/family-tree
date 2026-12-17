import 'package:family_tree/models/family.dart';
import 'package:family_tree/models/person.dart';

/// A test family (it used to ship in the app as the sample family). "ต้น" is "me".
Family buildSampleFamily() {
  final f = Family();
  const m = Gender.male, w = Gender.female;

  final me = f.add('ต้น', m, birthYear: 1995, id: 'me');
  final dad = f.addFather(me, 'สมชาย', birthYear: 1965);
  final mom = f.addMother(me, 'มาลี', birthYear: 1968);

  // Father's side
  final gpa = f.addFather(dad, 'เฮง', birthYear: 1935);
  f.addMother(dad, 'ลั้ง', birthYear: 1938);
  f.addFather(gpa, 'ซุ่ย', birthYear: 1910).alive = false;
  f.addSibling(gpa, 'เส็ง', m, birthYear: 1940); // อากง's younger brother: เหล่าเจ็ก
  final uncle1 = f.addSibling(dad, 'สมศักดิ์', m, birthYear: 1960);
  f.addSpouse(uncle1, 'วันดี', birthYear: 1962);
  final aunt1 = f.addSibling(dad, 'สมศรี', w, birthYear: 1962);
  f.addSpouse(aunt1, 'ประเสริฐ', birthYear: 1959);
  final uncle2 = f.addSibling(dad, 'สมพงษ์', m, birthYear: 1970);
  f.addSpouse(uncle2, 'จันทร์', birthYear: 1972);
  f.addSibling(dad, 'สมใจ', w, birthYear: 1973);
  // อากง's second wife and their son: father's younger half-brother (อาเจ็ก).
  final gma2 = f.addSpouse(gpa, 'ซิว', birthYear: 1950);
  f.addChild(gpa, 'สมหมาย', m, birthYear: 1976, otherParentId: gma2.id);
  f.addChild(uncle1, 'เก่ง', m, birthYear: 1988);
  f.addChild(uncle2, 'แพร', w, birthYear: 2000);

  // Mother's side
  f.addFather(mom, 'ฮวด', birthYear: 1940);
  f.addMother(mom, 'เกียง', birthYear: 1942);
  final auntM = f.addSibling(mom, 'มาลัย', w, birthYear: 1964);
  f.addSpouse(auntM, 'วิชัย', birthYear: 1961);
  final uncleM = f.addSibling(mom, 'มานพ', m, birthYear: 1971);
  f.addSpouse(uncleM, 'นิด', birthYear: 1973);
  f.addSibling(mom, 'มยุรี', w, birthYear: 1974);
  f.addChild(auntM, 'บิ๊ก', m, birthYear: 1990);
  f.addChild(uncleM, 'มิว', w, birthYear: 2001);

  // My generation
  final bro = f.addSibling(me, 'ตั้ม', m, birthYear: 1992);
  f.addSpouse(bro, 'แอน', birthYear: 1993);
  final sis = f.addSibling(me, 'ตาล', w, birthYear: 1998);
  f.addSpouse(sis, 'บอส', birthYear: 1997);
  f.addChild(bro, 'เพชร', m, birthYear: 2018);

  // My wife, her parents, our children
  final wife = f.addSpouse(me, 'ฝน', birthYear: 1996);
  f.addFather(wife, 'ชัย', birthYear: 1966);
  f.addMother(wife, 'พร', birthYear: 1969);
  final son = f.addChild(me, 'ภูมิ', m, birthYear: 2022);
  f.addChild(me, 'ใบเตย', w, birthYear: 2024);
  f.addSpouse(son, 'ข้าวฟ่าง', birthYear: 2023); // future daughter-in-law

  // Full names: the father's line is แซ่ตั้ง (陳), the mother's line แซ่ลิ้ม (林).
  const full = {
    'ต้น': 'ธนากร ตั้งสกุล',
    'สมชาย': 'สมชาย ตั้งสกุล',
    'มาลี': 'มาลี ตั้งสกุล',
    'เฮง': 'เฮง แซ่ตั้ง',
    'ลั้ง': 'ลั้ง แซ่ตั้ง',
    'สมศักดิ์': 'สมศักดิ์ ตั้งสกุล',
    'ฮวด': 'ฮวด แซ่ลิ้ม',
    'เกียง': 'เกียง แซ่ลิ้ม',
    'ตั้ม': 'ธนพล ตั้งสกุล',
    'ฝน': 'วรรณา ตั้งสกุล',
  };
  for (final p in f.people.values) {
    p.fullName = full[p.name] ?? '';
  }

  f.meId = me.id;
  return f;
}
