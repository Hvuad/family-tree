/// Kinship term table: Thai, Teochew (แต้จิ๋ว) and Hainanese (ไหหลำ).
///
/// Sources (researched 2026-12):
/// - Teochew in Thai script: mangozero.com/chinese-family-plan, nanitalk.com
///   (ลำดับญาติคนจีน, incl. terms from an old Teochew primer on Wikisource),
///   sanook.com/campus/1403576, eventpop.me (addressing Thai-Chinese family
///   members), board.postjung.com/1691240 (characters + romanization).
/// - Hainanese: blog.sina.com.cn/s/blog_48ad1a0f0100usch (海南话常见称呼, with
///   tone romanization), and 刘剑三《海南汉语方言姑姨舅类亲属称谓研究》
///   (海南大学学报 2001): 姑/姨/舅 terms split elder vs younger and are shared
///   by the father's and mother's sides.
///
/// Readings with no source are marked unconfirmed ([teochewSourced] /
/// [hainanSourced] false) and shown with a "?" in the app. "—" means no
/// term is known.
library;

enum KinCategory { self, close, paternal, maternal, inlaw }

extension KinCategoryLabel on KinCategory {
  String get label => switch (this) {
        KinCategory.self => 'ตัวเอง',
        KinCategory.close => 'ครอบครัวใกล้ชิด',
        KinCategory.paternal => 'ฝั่งพ่อ',
        KinCategory.maternal => 'ฝั่งแม่',
        KinCategory.inlaw => 'เขย สะใภ้ และหลาน',
      };
}

/// "No known term" marker.
const noTerm = '—';

class KinTerm {
  const KinTerm({
    required this.key,
    required this.category,
    required this.relation,
    required this.thai,
    required this.hanzi,
    required this.teochew,
    required this.hainan,
    this.fallback = false,
    this.prefixed = false,
  });

  final String key;
  final KinCategory category;

  /// Thai description of the relationship, e.g. "พี่ชายของพ่อ".
  final String relation;
  final String thai;
  final String hanzi;
  final String teochew;
  final String hainan;

  /// True when no proper term was found and [thai] is only a description.
  final bool fallback;

  /// True when a birth-order prefix (大/二/三…) was added.
  final bool prefixed;

  /// The Teochew reading is backed by a source.
  bool get teochewSourced => teochew != noTerm && _teochewSourced.contains(key);

  /// The Hainanese reading is backed by a source (prefixed forms are not).
  bool get hainanSourced => hainan != noTerm && !prefixed && _hainanSourced.contains(key);

  KinTerm copyWith({
    String? thai,
    String? hanzi,
    String? teochew,
    String? hainan,
    String? relation,
    bool? prefixed,
  }) =>
      KinTerm(
        key: key,
        category: category,
        relation: relation ?? this.relation,
        thai: thai ?? this.thai,
        hanzi: hanzi ?? this.hanzi,
        teochew: teochew ?? this.teochew,
        hainan: hainan ?? this.hainan,
        fallback: fallback,
        prefixed: prefixed ?? this.prefixed,
      );
}

const _c = KinCategory.close;
const _p = KinCategory.paternal;
const _m = KinCategory.maternal;
const _i = KinCategory.inlaw;

KinTerm _t(String key, KinCategory cat, String rel, String th, String hz, String tc, String hn) =>
    KinTerm(key: key, category: cat, relation: rel, thai: th, hanzi: hz, teochew: tc, hainan: hn);

final List<KinTerm> kinTermList = [
  _t('self', KinCategory.self, 'ตัวเอง', 'ฉัน', '我', 'อั๊ว', 'อัว'),
  // ---- parents & ancestors
  _t('F', _c, 'พ่อ', 'พ่อ', '阿爸 / 爹', 'ป๊า / เตี่ย', 'อาบ๊า / เบ'),
  _t('M', _c, 'แม่', 'แม่', '阿媽 / 阿母', 'ม๊า / อาบ๊อ', 'อาม้า / ไม่'),
  _t('F.F', _c, 'พ่อของพ่อ', 'ปู่', '阿公', 'อากง (ไหล่กง)', 'อากง'),
  _t('F.M', _c, 'แม่ของพ่อ', 'ย่า', '阿嬤', 'อาม่า (ไหล่ม่า)', 'อาม่า'),
  _t('M.F', _c, 'พ่อของแม่', 'ตา', '外公', 'อากง (หวั่วกง)', 'อากง'),
  _t('M.M', _c, 'แม่ของแม่', 'ยาย', '外嬤', 'อาม่า (หวั่วม่า)', 'อาม่า / อาแน่'),
  _t('GGF', _c, 'พ่อของปู่ย่าตายาย', 'ทวด', '祖公', 'โจวกง / เหล่ากง', noTerm),
  _t('GGM', _c, 'แม่ของปู่ย่าตายาย', 'ทวด', '祖嬤', 'โจวม่า / เหล่าม่า', noTerm),
  _t('GGGP', _c, 'พ่อแม่ของทวด', 'เทียด', '高祖', noTerm, noTerm),
  // ---- step-parents (another spouse of a parent)
  _t('F.W', _c, 'ภรรยาอีกคนของพ่อ', 'แม่เลี้ยง', '後母', noTerm, noTerm),
  _t('M.H', _c, 'สามีอีกคนของแม่', 'พ่อเลี้ยง', '後父', noTerm, noTerm),
  // ---- siblings
  _t('eB', _c, 'พี่ชาย', 'พี่ชาย', '阿兄', 'อาเฮีย', 'อาโก๊'),
  _t('eZ', _c, 'พี่สาว', 'พี่สาว', '阿姐', 'อาเจ๊', 'อาเจ๊'),
  _t('yB', _c, 'น้องชาย', 'น้องชาย', '阿弟', 'อาตี๋', 'อาดี'),
  _t('yZ', _c, 'น้องสาว', 'น้องสาว', '阿妹', 'อาหมวย', 'อามุ่ย'),
  // ---- spouse & descendants
  _t('H', _c, 'สามี', 'สามี', '翁', 'อัง', 'อาง'),
  _t('W', _c, 'ภรรยา', 'ภรรยา', '某', 'บ้อ', 'โบ'),
  _t('S', _c, 'ลูกชาย', 'ลูกชาย', '後生', 'เหาแซ', 'เกี้ย'),
  _t('D', _c, 'ลูกสาว', 'ลูกสาว', '諸娘囝', 'จือเนี้ยเกี้ย', 'ชาบอเกี้ย'),
  _t('GC', _c, 'ลูกของลูก', 'หลาน', '孫', 'ซึง', 'ตุ่น'),
  _t('GGC', _c, 'หลานของลูก', 'เหลน', '曾孫', 'เจ็งซึง', 'เจ็งตุ่น'),
  _t('SC', _i, 'ลูกของคู่สมรส (ไม่ใช่ลูกเรา)', 'ลูกเลี้ยง', '前人囝', noTerm, noTerm),
  // ---- father's side
  _t('F.eB', _p, 'พี่ชายของพ่อ', 'ลุง', '阿伯', 'อาแปะ', 'เบ๊ะเด'),
  _t('F.eB.W', _p, 'ภรรยาของพี่ชายพ่อ', 'ป้า', '阿姆', 'อาอึ้ม', 'เบ๊ะนิน'),
  _t('F.yB', _p, 'น้องชายของพ่อ', 'อา', '阿叔', 'อาเจ็ก', 'จิบเด'),
  _t('F.yB.W', _p, 'ภรรยาของน้องชายพ่อ', 'อา (สะใภ้)', '阿嬸', 'อาซิ่ม', 'ติ่มนิน'),
  _t('F.eZ', _p, 'พี่สาวของพ่อ', 'ป้า', '阿姑', 'อาโกว', 'อาโว่'),
  _t('F.yZ', _p, 'น้องสาวของพ่อ', 'อา', '阿姑', 'อาโกว', 'โกวไม่'),
  _t('F.eZ.H', _p, 'สามีของพี่สาวพ่อ', 'ลุง (เขย)', '姑丈', 'โกวเตี๋ย', 'โว่เด'),
  _t('F.yZ.H', _p, 'สามีของน้องสาวพ่อ', 'อา (เขย)', '姑丈', 'โกวเตี๋ย', 'โกวเด'),
  // grandparents' siblings, father's side
  _t('F.F.eB', _p, 'พี่ชายของปู่', 'ปู่', '老伯', 'เหล่าแปะ', noTerm),
  _t('F.F.yB', _p, 'น้องชายของปู่', 'ปู่', '老叔', 'เหล่าเจ็ก', noTerm),
  _t('F.F.Z', _p, 'พี่สาวหรือน้องสาวของปู่', 'ย่า', '老姑', 'เหล่าโกว', noTerm),
  _t('F.M.B', _p, 'พี่ชายหรือน้องชายของย่า', 'ปู่', '老舅', 'เหล่ากู๋', noTerm),
  _t('F.M.Z', _p, 'พี่สาวหรือน้องสาวของย่า', 'ย่า', '老姨', 'เหล่าอี๊', noTerm),
  // ---- mother's side
  _t('M.eB', _m, 'พี่ชายของแม่', 'ลุง', '阿舅', 'อากู๋', 'เบ๊ะเด'),
  _t('M.yB', _m, 'น้องชายของแม่', 'น้า', '阿舅', 'อากู๋', 'กู๋เด'),
  _t('M.eB.W', _m, 'ภรรยาของพี่ชายแม่', 'ป้า', '阿妗', 'อากิ๋ม', 'เบ๊ะนิน'),
  _t('M.yB.W', _m, 'ภรรยาของน้องชายแม่', 'น้า (สะใภ้)', '阿妗', 'อากิ๋ม', 'กิมนิน'),
  _t('M.eZ', _m, 'พี่สาวของแม่', 'ป้า', '阿姨', 'อาอี๊', 'อาโว่'),
  _t('M.yZ', _m, 'น้องสาวของแม่', 'น้า', '阿姨', 'อาอี๊', 'อาอี๋'),
  _t('M.eZ.H', _m, 'สามีของพี่สาวแม่', 'ลุง (เขย)', '姨丈', 'อี๊เตี๋ย', 'โว่เด'),
  _t('M.yZ.H', _m, 'สามีของน้องสาวแม่', 'น้า (เขย)', '姨丈', 'อี๊เตี๋ย', 'อี๋เด'),
  // grandparents' siblings, mother's side
  _t('M.F.B', _m, 'พี่ชายหรือน้องชายของตา', 'ตา', '老舅', 'เหล่ากู๋', noTerm),
  _t('M.F.Z', _m, 'พี่สาวหรือน้องสาวของตา', 'ยาย', '老姨', 'เหล่าอี๊', noTerm),
  _t('M.M.B', _m, 'พี่ชายหรือน้องชายของยาย', 'ตา', '老舅', 'เหล่ากู๋', noTerm),
  _t('M.M.Z', _m, 'พี่สาวหรือน้องสาวของยาย', 'ยาย', '老姨', 'เหล่าอี๊', noTerm),
  // ---- cousins
  _t('cousin.tang.eB', _p, 'ลูกชายของพี่น้องผู้ชายของพ่อ (แก่กว่า)', 'ลูกพี่ลูกน้อง (พี่ชาย)', '堂兄', 'ตึ๊งเฮีย', 'ดั่งโก'),
  _t('cousin.tang.eZ', _p, 'ลูกสาวของพี่น้องผู้ชายของพ่อ (แก่กว่า)', 'ลูกพี่ลูกน้อง (พี่สาว)', '堂姐', 'ตึ๊งเจ๊', 'ดั่งเจ๊'),
  _t('cousin.tang.yB', _p, 'ลูกชายของพี่น้องผู้ชายของพ่อ (อ่อนกว่า)', 'ลูกพี่ลูกน้อง (น้องชาย)', '堂弟', 'ตึ๊งตี๋', 'ดั่งดี'),
  _t('cousin.tang.yZ', _p, 'ลูกสาวของพี่น้องผู้ชายของพ่อ (อ่อนกว่า)', 'ลูกพี่ลูกน้อง (น้องสาว)', '堂妹', 'ตึ๊งหมวย', 'ดั่งมุ่ย'),
  _t('cousin.biao.eB', _m, 'ลูกชายของพี่น้องแม่หรือพี่น้องผู้หญิงของพ่อ (แก่กว่า)', 'ลูกพี่ลูกน้อง (พี่ชาย)', '表兄', 'เปี๋ยวเฮีย', 'เปี้ยวโก'),
  _t('cousin.biao.eZ', _m, 'ลูกสาวของพี่น้องแม่หรือพี่น้องผู้หญิงของพ่อ (แก่กว่า)', 'ลูกพี่ลูกน้อง (พี่สาว)', '表姐', 'เปี๋ยวเจ๊', 'เปี้ยวเจ๊'),
  _t('cousin.biao.yB', _m, 'ลูกชายของพี่น้องแม่หรือพี่น้องผู้หญิงของพ่อ (อ่อนกว่า)', 'ลูกพี่ลูกน้อง (น้องชาย)', '表弟', 'เปี๋ยวตี๋', 'เปี้ยวดี'),
  _t('cousin.biao.yZ', _m, 'ลูกสาวของพี่น้องแม่หรือพี่น้องผู้หญิงของพ่อ (อ่อนกว่า)', 'ลูกพี่ลูกน้อง (น้องสาว)', '表妹', 'เปี๋ยวหมวย', 'เปี้ยวมุ่ย'),
  // ---- siblings' spouses
  _t('eB.W', _i, 'ภรรยาของพี่ชาย', 'พี่สะใภ้', '阿嫂', 'อาซ้อ', 'อาโต่'),
  _t('eZ.H', _i, 'สามีของพี่สาว', 'พี่เขย', '阿郎 / 姐夫', 'อานึ้ง', 'อาเหยีย / อาโก'),
  _t('yB.W', _i, 'ภรรยาของน้องชาย', 'น้องสะใภ้', '小姆 / 弟婦', 'เสียอึ๊ม', 'ดีบู'),
  _t('yZ.H', _i, 'สามีของน้องสาว', 'น้องเขย', '妹婿', 'ม่วยไส่', 'มุ่ยไต'),
  // ---- spouse's family
  _t('W.F', _i, 'พ่อของภรรยา', 'พ่อตา', '丈人', 'เตี่ยนั้ง', 'เดี่ยนั้ง'),
  _t('W.M', _i, 'แม่ของภรรยา', 'แม่ยาย', '丈姆', 'เตี่ยอึ้ม', 'เดี่ยอึ้ม'),
  _t('H.F', _i, 'พ่อของสามี', 'พ่อสามี', '大官', 'ตั่วกัว', 'ด่วยกัว'),
  _t('H.M', _i, 'แม่ของสามี', 'แม่สามี', '大家', 'ตั่วแก', 'ด่วยแก'),
  _t('H.eB', _i, 'พี่ชายของสามี', 'พี่สามี', '大伯', noTerm, noTerm),
  _t('H.yB', _i, 'น้องชายของสามี', 'น้องสามี', '小叔', noTerm, noTerm),
  _t('H.eZ', _i, 'พี่สาวของสามี', 'พี่สามี', '大姑', noTerm, noTerm),
  _t('H.yZ', _i, 'น้องสาวของสามี', 'น้องสามี', '小姑', noTerm, noTerm),
  _t('W.eB', _i, 'พี่ชายของภรรยา', 'พี่ภรรยา', '大舅', noTerm, noTerm),
  _t('W.yB', _i, 'น้องชายของภรรยา', 'น้องภรรยา', '小舅', noTerm, noTerm),
  _t('W.eZ', _i, 'พี่สาวของภรรยา', 'พี่ภรรยา', '大姨', noTerm, noTerm),
  _t('W.yZ', _i, 'น้องสาวของภรรยา', 'น้องภรรยา', '小姨', noTerm, noTerm),
  _t('S.W', _i, 'ภรรยาของลูกชาย', 'ลูกสะใภ้', '新婦', 'ซิมปู', 'ติมบู'),
  _t('D.H', _i, 'สามีของลูกสาว', 'ลูกเขย', '囝婿', 'เกี้ยไซ', 'เกี้ยไต'),
  _t('B.C', _i, 'ลูกของพี่น้องผู้ชาย', 'หลาน', '侄', 'ติ๊ก', 'ดิก'),
  _t('Z.C', _i, 'ลูกของพี่น้องผู้หญิง', 'หลาน', '外甥', 'หงั่วแซ', 'อวั่วแต'),
];

final Map<String, KinTerm> kinTerms = {for (final t in kinTermList) t.key: t};

/// Teochew readings confirmed by the Thai-language sources above.
const _teochewSourced = {
  'F', 'M', 'F.F', 'F.M', 'M.F', 'M.M', 'GGF', 'GGM',
  'eB', 'eZ', 'yB', 'yZ',
  'F.eB', 'F.eB.W', 'F.yB', 'F.yB.W', 'F.eZ', 'F.yZ', 'F.eZ.H', 'F.yZ.H',
  'M.eB', 'M.yB', 'M.eB.W', 'M.yB.W', 'M.eZ', 'M.yZ', 'M.eZ.H', 'M.yZ.H',
  'F.F.eB', 'F.F.yB', 'F.F.Z', 'M.F.B', 'M.F.Z', 'M.M.B', 'M.M.Z',
  'eB.W', 'eZ.H', 'yB.W', 'yZ.H',
};

/// Hainanese readings confirmed by the sources above.
const _hainanSourced = {
  'F', 'M', 'F.F', 'F.M', 'M.F', 'M.M',
  'eB', 'eZ', 'eB.W', 'eZ.H',
  'F.eB', 'F.eB.W', 'F.yB', 'F.yB.W', 'F.eZ', 'F.yZ', 'F.eZ.H', 'F.yZ.H',
  'M.eB', 'M.yB', 'M.eB.W', 'M.yB.W', 'M.eZ', 'M.yZ', 'M.eZ.H', 'M.yZ.H',
};

/// Birth-order prefixes: index 0 = eldest (大). Teochew spellings follow
/// mangozero.com / nanitalk.com.
const orderHanzi = ['大', '二', '三', '四', '五', '六', '七', '八', '九'];
const orderTeochew = ['ตั่ว', 'หยี่', 'ซา', 'สี่', 'โหงว', 'ลัก', 'ชิก', 'โป่ย', 'เก๋า'];
const orderHainan = ['ด่วย', 'หยี', 'ตา', 'ตี', 'โง่ว', 'ลัก', 'ฉิก', 'ป๊อย', 'เก๊า'];
const orderThai = ['คนโต', 'คนที่ 2', 'คนที่ 3', 'คนที่ 4', 'คนที่ 5', 'คนที่ 6', 'คนที่ 7', 'คนที่ 8', 'คนที่ 9'];
const orderEnglish = ['eldest', '2nd', '3rd', '4th', '5th', '6th', '7th', '8th', '9th'];

/// English names for each term key (used by the English UI).
const kinTermEnglish = <String, String>{
  'self': 'Me',
  'F': 'Father',
  'M': 'Mother',
  'F.F': 'Paternal grandfather',
  'F.M': 'Paternal grandmother',
  'M.F': 'Maternal grandfather',
  'M.M': 'Maternal grandmother',
  'GGF': 'Great-grandfather',
  'GGM': 'Great-grandmother',
  'GGGP': 'Great-great-grandparent',
  'F.W': 'Stepmother',
  'M.H': 'Stepfather',
  'eB': 'Elder brother',
  'eZ': 'Elder sister',
  'yB': 'Younger brother',
  'yZ': 'Younger sister',
  'H': 'Husband',
  'W': 'Wife',
  'S': 'Son',
  'D': 'Daughter',
  'GC': 'Grandchild',
  'GGC': 'Great-grandchild',
  'SC': 'Stepchild',
  'F.eB': "Father's elder brother",
  'F.eB.W': "Father's elder brother's wife",
  'F.yB': "Father's younger brother",
  'F.yB.W': "Father's younger brother's wife",
  'F.eZ': "Father's elder sister",
  'F.yZ': "Father's younger sister",
  'F.eZ.H': "Father's elder sister's husband",
  'F.yZ.H': "Father's younger sister's husband",
  'F.F.eB': "Grandfather's elder brother",
  'F.F.yB': "Grandfather's younger brother",
  'F.F.Z': "Grandfather's sister",
  'F.M.B': "Grandmother's brother (father's side)",
  'F.M.Z': "Grandmother's sister (father's side)",
  'M.eB': "Mother's elder brother",
  'M.yB': "Mother's younger brother",
  'M.eB.W': "Mother's elder brother's wife",
  'M.yB.W': "Mother's younger brother's wife",
  'M.eZ': "Mother's elder sister",
  'M.yZ': "Mother's younger sister",
  'M.eZ.H': "Mother's elder sister's husband",
  'M.yZ.H': "Mother's younger sister's husband",
  'M.F.B': "Grandfather's brother (mother's side)",
  'M.F.Z': "Grandfather's sister (mother's side)",
  'M.M.B': "Grandmother's brother (mother's side)",
  'M.M.Z': "Grandmother's sister (mother's side)",
  'cousin.tang.eB': "Elder male cousin (father's brother's son)",
  'cousin.tang.eZ': "Elder female cousin (father's brother's daughter)",
  'cousin.tang.yB': "Younger male cousin (father's brother's son)",
  'cousin.tang.yZ': "Younger female cousin (father's brother's daughter)",
  'cousin.biao.eB': 'Elder male cousin (other side)',
  'cousin.biao.eZ': 'Elder female cousin (other side)',
  'cousin.biao.yB': 'Younger male cousin (other side)',
  'cousin.biao.yZ': 'Younger female cousin (other side)',
  'eB.W': "Elder brother's wife",
  'eZ.H': "Elder sister's husband",
  'yB.W': "Younger brother's wife",
  'yZ.H': "Younger sister's husband",
  'W.F': "Wife's father",
  'W.M': "Wife's mother",
  'H.F': "Husband's father",
  'H.M': "Husband's mother",
  'H.eB': "Husband's elder brother",
  'H.yB': "Husband's younger brother",
  'H.eZ': "Husband's elder sister",
  'H.yZ': "Husband's younger sister",
  'W.eB': "Wife's elder brother",
  'W.yB': "Wife's younger brother",
  'W.eZ': "Wife's elder sister",
  'W.yZ': "Wife's younger sister",
  'S.W': 'Daughter-in-law',
  'D.H': 'Son-in-law',
  'B.C': "Brother's child (nephew/niece)",
  'Z.C': "Sister's child (nephew/niece)",
};
