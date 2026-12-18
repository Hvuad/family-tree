import 'package:flutter/widgets.dart';

import 'state/app_state.dart' show TreeStyle;
import 'sync/sync.dart' show SyncStatus;

enum UiLang { th, en }

/// UI strings in Thai and English. Kinship terms themselves stay in
/// Thai / Teochew / Hainanese; only the interface changes.
class S {
  const S(this.lang);
  final UiLang lang;

  /// Follows the app locale, so it updates when the language changes and
  /// is also safe to call from event handlers.
  static S of(BuildContext context) =>
      S(Localizations.maybeLocaleOf(context)?.languageCode == 'en' ? UiLang.en : UiLang.th);

  bool get th => lang == UiLang.th;
  String _(String thai, String en) => th ? thai : en;

  // Home
  String get appTitle => _('ตระกูลของฉัน', 'My Family Clan');
  String get appSubtitle =>
      _('เรียกญาติให้ถูก ไทย · แต้จิ๋ว · ไหหลำ', 'Call your kin right · Thai · Teochew · Hainanese');
  String get familyTree => _('ต้นไม้ครอบครัว', 'Family Tree');
  String get familyTreeSub => _('สร้างและดูคำเรียกญาติ', 'Build it, see every title');
  String get play => _('เล่นเกมทายคำเรียก', 'Play the Quiz');
  String get playSub => _('สะสมแต้ม ดาว และเหรียญรางวัล', 'Earn points, stars & badges');
  String get collection => _('สมุดสะสมการ์ด', 'Card Collection');
  String get collectionSub => _('การ์ดคำเรียกที่ปลดล็อกแล้ว', 'Kinship cards you unlocked');
  String get glossary => _('คำเรียกทั้งหมด', 'Glossary');
  String get glossarySub => _('ตารางคำเรียกญาติ', 'All kinship terms');
  String get settings => _('ตั้งค่า', 'Settings');
  String get points => _('แต้ม', 'pts');
  String get badges => _('เหรียญ', 'Badges');

  // Tree
  String get me => _('ฉัน', 'Me');
  String get myFamily => _('ครอบครัวของฉัน', 'My family');
  String get centerOnMe => _('กลับมาที่ฉัน', 'Center on me');
  // ---- account & sync
  String get account => _('บัญชีและการซิงก์', 'Account & sync');
  String get accountHint => _('เข้าสู่ระบบเพื่อเก็บต้นไม้ไว้บนเซิร์ฟเวอร์ ใช้ได้หลายเครื่อง แชร์ให้ญาติแก้ไขด้วยกัน และย้อนกลับทุกการแก้ไข',
      'Sign in to keep your tree on the server, use it on several devices, edit it together with relatives and undo any change');
  String get welcomeHint => _('สมัครสมาชิกหรือเข้าสู่ระบบเพื่อเริ่มสร้างต้นไม้ครอบครัว ข้อมูลจะเก็บไว้บนเซิร์ฟเวอร์ ใช้ได้ทุกเครื่องและแชร์ให้ญาติได้',
      'Create an account or sign in to start your family tree. It is kept on the server, so it works on every device and you can share it with relatives');
  String get signIn => _('เข้าสู่ระบบ', 'Sign in');
  String get checkEmailTitle => _('ตรวจสอบอีเมลของคุณ', 'Check your email');
  String checkEmailBody(String email) => _('เราส่งลิงก์ยืนยันไปที่ $email แล้ว เปิดอีเมลแล้วกดลิงก์ (ใช้ได้ 24 ชั่วโมง) จากนั้นกลับมาเข้าสู่ระบบ ถ้าไม่เห็น ลองดูในโฟลเดอร์สแปม',
      'We sent a confirmation link to $email. Open it (it works for 24 hours), then come back and sign in. If you can\'t find it, check your spam folder');
  String get backToSignIn => _('กลับไปเข้าสู่ระบบ', 'Back to sign in');
  String get emailVerifiedNotice => _('ยืนยันอีเมลเรียบร้อย เข้าสู่ระบบได้เลย', 'Email confirmed. You can sign in now');
  String get verifyLinkBad => _('ลิงก์ยืนยันไม่ถูกต้องหรือหมดอายุ ลองเข้าสู่ระบบเพื่อรับลิงก์ใหม่', 'That confirmation link is invalid or has expired. Sign in to get a new one');
  String get forgotPassword => _('ลืมรหัสผ่าน?', 'Forgot password?');
  String get forgotBody => _('ใส่อีเมลของบัญชี เราจะส่งลิงก์สำหรับตั้งรหัสผ่านใหม่ให้', "Enter your account's email and we'll send a link to choose a new password");
  String get sendLink => _('ส่งลิงก์', 'Send link');
  String resetSent(String email) => _('ถ้า $email มีบัญชีอยู่ ลิงก์ตั้งรหัสผ่านใหม่กำลังส่งไป (ใช้ได้ 1 ชั่วโมง)',
      'If $email has an account, a reset link is on its way (it works for 1 hour)');
  String get resetTitle => _('ตั้งรหัสผ่านใหม่', 'Choose a new password');
  String get newPassword => _('รหัสผ่านใหม่ (อย่างน้อย 8 ตัว)', 'New password (8+ characters)');
  String get confirmPassword => _('พิมพ์รหัสผ่านใหม่อีกครั้ง', 'Type the new password again');
  String get installApp => _('ติดตั้งแอปบนเครื่องนี้', 'Install the app on this device');
  String get installAppBody => _('เปิดจากหน้าจอโฮมได้เหมือนแอป ใช้ได้แม้ไม่มีเน็ต', 'Open it from your home screen like an app, even offline');
  String get installIos => _('ใน Safari กดปุ่มแชร์ (สี่เหลี่ยมมีลูกศรขึ้น) แล้วเลือก "เพิ่มไปยังหน้าจอโฮม"',
      'In Safari, tap the Share button (the square with an arrow), then "Add to Home Screen"');
  String get installOther => _('เปิดเมนูของเบราว์เซอร์ แล้วเลือก "ติดตั้งแอป" หรือ "เพิ่มไปยังหน้าจอโฮม" (Safari บน Mac: เมนูไฟล์ > เพิ่มไปยัง Dock)',
      'Open the browser menu and choose "Install app" or "Add to Home Screen" (Safari on a Mac: File > Add to Dock)');
  String get repeatPassword => _('ยืนยันรหัสผ่าน (พิมพ์อีกครั้ง)', 'Confirm password (type it again)');
  String get showPassword => _('แสดงรหัสผ่าน', 'Show password');
  String get hidePassword => _('ซ่อนรหัสผ่าน', 'Hide password');
  String get passwordsDiffer => _('รหัสผ่านสองช่องไม่ตรงกัน', "The two passwords don't match");
  String get savePassword => _('บันทึกรหัสผ่าน', 'Save password');
  String get passwordChanged => _('เปลี่ยนรหัสผ่านแล้ว ทุกเครื่องถูกออกจากระบบ เข้าสู่ระบบด้วยรหัสผ่านใหม่ได้เลย',
      'Password changed. Every device was signed out: sign in with the new password');
  String get close => _('ปิด', 'Close');
  String get signUp => _('สมัครสมาชิก', 'Create account');
  String get signOut => _('ออกจากระบบ', 'Sign out');
  String get haveAccount => _('มีบัญชีแล้ว? เข้าสู่ระบบ', 'Have an account? Sign in');
  String get noAccount => _('ยังไม่มีบัญชี? สมัครสมาชิก', 'No account? Create one');
  String get accountName => _('ชื่อที่ญาติจะเห็น', 'Name relatives will see');
  String get email => _('อีเมล', 'Email');
  String get password => _('รหัสผ่าน (อย่างน้อย 8 ตัว)', 'Password (8+ characters)');
  String get signedInAs => _('เข้าสู่ระบบในชื่อ', 'Signed in as');
  String get familyOnServer => _('ต้นไม้บนเซิร์ฟเวอร์', 'Family on the server');
  String versionN(int v) => _('เวอร์ชัน $v', 'version $v');
  String get syncNow => _('ซิงก์ตอนนี้', 'Sync now');
  String syncStatus(SyncStatus st) => switch (st) {
        SyncStatus.signedOut => _('ยังไม่ได้เข้าสู่ระบบ', 'Not signed in'),
        SyncStatus.idle => _('ซิงก์แล้ว', 'Synced'),
        SyncStatus.syncing => _('กำลังซิงก์…', 'Syncing…'),
        SyncStatus.offline => _('ออฟไลน์ — จะซิงก์เมื่อเชื่อมต่อได้', 'Offline — will sync when connected'),
        SyncStatus.error => _('ซิงก์ไม่สำเร็จ', 'Sync failed'),
      };
  String get conflictNotice => _('มีคนอื่นแก้ไขต้นไม้ก่อน จึงโหลดฉบับล่าสุดมาแทน การแก้ไขล่าสุดของคุณยังไม่ถูกบันทึก ลองแก้ไขอีกครั้ง',
      'Someone else saved first, so the latest tree was loaded. Your last change was not saved; please redo it.');
  String get uploadOrDownload => _('ต้นไม้ในเครื่องนี้ไม่ตรงกับบนเซิร์ฟเวอร์', "This device's tree differs from the server's");
  String get uploadOrDownloadBody => _('อัปโหลดของเครื่องนี้ (ฉบับบนเซิร์ฟเวอร์ยังอยู่ในประวัติ ย้อนกลับได้) หรือโหลดของเซิร์ฟเวอร์มาแทน?',
      "Upload this device's tree (the server's stays in the history, so it can be restored), or download the server's?");
  String get upload => _('อัปโหลดของเครื่องนี้', 'Upload mine');
  String get download => _('ใช้ของเซิร์ฟเวอร์', "Use the server's");
  String get readOnly => _('ดูได้อย่างเดียว — การแก้ไขในเครื่องนี้จะไม่ถูกบันทึกขึ้นเซิร์ฟเวอร์', "View only — edits on this device won't be saved to the server");
  String authError(String code) => switch (code) {
        'offline' => _('เชื่อมต่อเซิร์ฟเวอร์ไม่ได้', "Can't reach the server"),
        'INVALID_EMAIL_OR_PASSWORD' || 'unauthorized' => _('อีเมลหรือรหัสผ่านไม่ถูกต้อง', 'Wrong email or password'),
        'USER_ALREADY_EXISTS' || 'USER_ALREADY_EXISTS_USE_ANOTHER_EMAIL' => _('อีเมลนี้มีบัญชีแล้ว', 'This email already has an account'),
        'PASSWORD_TOO_SHORT' => _('รหัสผ่านสั้นเกินไป', 'Password is too short'),
        'INVALID_EMAIL' => _('อีเมลไม่ถูกต้อง', 'Invalid email'),
        'EMAIL_NOT_VERIFIED' => _('ยังไม่ได้ยืนยันอีเมล เราส่งลิงก์ยืนยันไปใหม่แล้ว เปิดอีเมลแล้วกดลิงก์ก่อนเข้าสู่ระบบ',
            'Your email is not confirmed yet. We sent a new link: open it, then sign in'),
        'invite_used' => _('ลิงก์เชิญนี้ถูกใช้ไปแล้ว ขอลิงก์ใหม่จากคนที่ส่งมา', 'This invite link was already used. Ask for a new one'),
        'invite_expired' => _('ลิงก์เชิญนี้หมดอายุแล้ว ขอลิงก์ใหม่จากคนที่ส่งมา', 'This invite link has expired. Ask for a new one'),
        'invite_not_found' => _('ลิงก์เชิญไม่ถูกต้อง', 'This invite link is not valid'),
        'own_family' => _('นี่คือลิงก์ที่คุณสร้างเอง ส่งให้คนนั้นเปิดนะ', 'This is your own invite link: send it to that person'),
        'person_not_found' => _('ไม่พบคนนี้ในต้นไม้บนเซิร์ฟเวอร์', 'This person is not in the tree on the server'),
        'INVALID_TOKEN' => _('ลิงก์ไม่ถูกต้องหรือหมดอายุ ขอลิงก์ใหม่อีกครั้ง', 'This link is invalid or has expired. Ask for a new one'),
        _ => _('เกิดข้อผิดพลาด ($code)', 'Something went wrong ($code)'),
      };

  // ---- invite links
  String get shareLink => _('แชร์ลิงก์', 'Share link');
  String inviteTitle(String name) => _('ชวน $name มาร่วมต้นไม้', 'Invite $name');
  String inviteBody(String name) => _(
      'สร้างลิงก์ส่งให้ $name เมื่อเปิดลิงก์แล้วสมัครหรือเข้าสู่ระบบ จะได้เห็นต้นไม้นี้ โดยเป็น "$name" ในต้นไม้ ลิงก์ใช้ได้ครั้งเดียว ภายใน 7 วัน',
      'Make a link to send to $name. When they open it and sign in, they see this tree as "$name". The link works once, within 7 days.');
  String get makeLink => _('สร้างลิงก์', 'Make link');
  String get copyLink => _('คัดลอก', 'Copy');
  String get linkCopied => _('คัดลอกลิงก์แล้ว', 'Link copied');
  String get sendInvite => _('ส่งต่อ', 'Send');
  String inviteMessage(String name, String link) =>
      _('มาร่วมต้นไม้ครอบครัวของเรากัน! คุณคือ "$name" ในต้นไม้ เปิดลิงก์นี้: $link', 'Join our family tree! You are "$name" in it. Open this link: $link');
  String invitedYou(String by, String family, String person) => _(
      '$by ชวนคุณเข้าร่วมต้นไม้ครอบครัว "$family" โดยคุณคือ "$person"', '$by invited you to the family tree "$family", as "$person"');
  String get inviteSignIn => _('สมัครหรือเข้าสู่ระบบด้านล่างเพื่อเข้าร่วม', 'Create an account or sign in below to join');
  String get join => _('เข้าร่วม', 'Join');
  String get notNow => _('ไว้ทีหลัง', 'Not now');
  String joined(String family) => _('เข้าร่วมต้นไม้ "$family" แล้ว', 'You joined "$family"');
  String get needSignInToShare => _('เข้าสู่ระบบก่อน จึงจะแชร์ลิงก์ได้', 'Sign in to share links');

  // ---- glossary editing
  String get addTerm => _('เพิ่มคำเรียก', 'Add a term');
  String get editTerm => _('แก้ไขคำเรียก', 'Edit term');
  String get termRelation => _('ความสัมพันธ์ (เช่น พี่ชายของพ่อ)', "Relationship (e.g. father's older brother)");
  String get termEnglish => _('ภาษาอังกฤษ', 'English');
  String get termHanzi => _('อักษรจีน', 'Chinese characters');
  String get termNote => _('หมายเหตุ', 'Note');
  String get termOther => _('อื่น ๆ', 'Other');
  String get termAdded => _('เพิ่มโดยผู้ใช้', 'added by a user');
  String get termNeeds => _('กรอกความสัมพันธ์และคำเรียกภาษาไทย', 'Fill in the relationship and the Thai term');
  String get signInToAddTerm => _('เข้าสู่ระบบก่อน จึงจะเพิ่มคำเรียกได้', 'Sign in to add terms');
  String get deleteTerm => _('ลบคำเรียก', 'Delete term');
  String get confirmDeleteTerm => _('ลบคำเรียกนี้?', 'Delete this term?');

  // ---- history
  String get history => _('ประวัติการแก้ไข', 'Edit history');
  String get noHistory => _('ยังไม่มีประวัติ', 'No history yet');
  String byWho(String name) => _('โดย $name', 'by $name');
  String added(int n) => _('เพิ่ม $n คน', '$n added');
  String removed(int n) => _('ลบ $n คน', '$n removed');
  String changed(int n) => _('แก้ $n คน', '$n edited');
  String revertedTo(int v) => _('ย้อนกลับไปเวอร์ชัน $v', 'Reverted to version $v');
  String get revertHere => _('ย้อนกลับไปเวอร์ชันนี้', 'Restore this version');
  String revertConfirm(int v) => _('ย้อนต้นไม้กลับไปเป็นเวอร์ชัน $v? จะบันทึกเป็นเวอร์ชันใหม่ ประวัติเดิมยังอยู่ครบ',
      'Restore the tree to version $v? It is saved as a new version; the history is kept.');
  String get reverted => _('ย้อนกลับเรียบร้อย', 'Restored');
  String get current => _('ปัจจุบัน', 'Current');
  String get loadMore => _('โหลดเพิ่ม', 'Load more');
  String peopleN(int n) => _('$n คน', '$n people');
  String fieldName(String f) => switch (f) {
        'name' => _('ชื่อเล่น', 'nickname'),
        'fullName' => _('ชื่อจริง', 'full name'),
        'gender' => _('เพศ', 'gender'),
        'birthYear' => _('ปีเกิด', 'birth year'),
        'alive' => _('สถานะ', 'living'),
        'fatherId' => _('พ่อ', 'father'),
        'motherId' => _('แม่', 'mother'),
        'spouseIds' => _('คู่สมรส', 'spouse'),
        'photo' => _('รูป', 'photo'),
        _ => f,
      };

  // ---- members
  String get members => _('สมาชิกที่แชร์', 'Shared with');
  String get addMember => _('แชร์ให้ญาติ', 'Share with a relative');
  String get memberEmailHint => _('อีเมลของญาติ (ต้องสมัครบัญชีแล้ว)', "Relative's email (they need an account)");
  String roleName(String r) => switch (r) {
        'owner' => _('เจ้าของ', 'Owner'),
        'editor' => _('แก้ไขได้', 'Can edit'),
        'viewer' => _('ดูได้อย่างเดียว', 'View only'),
        _ => r,
      };
  String memberError(String code) => switch (code) {
        'user_not_found' => _('ไม่พบบัญชีของอีเมลนี้', 'No account with this email'),
        'already_member' => _('คนนี้อยู่ในครอบครัวแล้ว', 'Already a member'),
        _ => authError(code),
      };

  String get playSound => _('ฟังเสียง', 'Play sound');
  String get fitAll => _('ดูทั้งครอบครัว', 'Show everyone');
  String get treeStyle => _('สไตล์ต้นไม้', 'Tree style');
  String treeStyleName(TreeStyle t) => switch (t) {
        TreeStyle.storybook => _('นิทานภาพ', 'Storybook'),
        TreeStyle.lantern => _('เทศกาลโคมแดง', 'Lantern Night'),
        TreeStyle.ink => _('ภาพวาดหมึกจีน', 'Ink Scroll'),
        TreeStyle.galaxy => _('กลุ่มดาว', 'Constellation'),
        TreeStyle.compact => _('ภาพรวม', 'Compact'),
      };
  String treeStyleDesc(TreeStyle t) => switch (t) {
        TreeStyle.storybook => _('กิ่งไม้ ใบไม้ และดอกไม้', 'Branches, leaves and blossoms'),
        TreeStyle.lantern => _('ด้ายทองกับโคมไฟสีแดง', 'Golden threads and red lanterns'),
        TreeStyle.ink => _('พู่กันหมึกบนกระดาษสา', 'Brush strokes on rice paper'),
        TreeStyle.galaxy => _('เส้นดาวเชื่อมทุกคนในครอบครัว', 'A family drawn in the stars'),
        TreeStyle.compact => _('ย่อทุกคนให้พอดีในจอเดียว', 'The whole family on one screen'),
      };
  String get welcomeTitle => _('เริ่มปลูกต้นไม้ครอบครัว', 'Plant your family tree');
  String get welcomeBody =>
      _('ใส่ชื่อของคุณเพื่อเริ่มต้น', 'Enter your name to begin');
  String get yourName => _('ชื่อเล่นของคุณ', 'Your nickname');
  String get start => _('เริ่มเลย', "Let's go");
  String get tapToEdit => _('แตะที่คนเพื่อแก้ไขหรือเพิ่มญาติ', 'Tap a person to edit or add relatives');
  String get paternal => _('ฝั่งพ่อ', "Father's side");
  String get maternal => _('ฝั่งแม่', "Mother's side");
  String get inLaws => _('ฝั่งคู่ครอง', "Spouse's side");

  // Person sheet
  String get name => _('ชื่อ', 'Name');
  String get nickname => _('ชื่อเล่น', 'Nickname');
  String get fullName => _('ชื่อ-นามสกุล', 'Full name');
  String get optional => _('ไม่บังคับ', 'optional');
  String get male => _('ชาย', 'Male');
  String get female => _('หญิง', 'Female');
  String get birthYear => _('ปีเกิด (ค.ศ. หรือ พ.ศ.)', 'Birth year');
  String get byYear => _('ปีเกิด', 'Birth year');
  String get byAge => _('อายุ', 'Age');
  String get ageNow => _('อายุตอนนี้ (ปี)', 'Age now (years)');
  String bornIn(int y) => _('เกิดปี ค.ศ. $y (พ.ศ. ${y + 543})', 'Born in $y');
  String get alive => _('ยังมีชีวิตอยู่', 'Living');
  String age(int n) => _('อายุ $n ปี', n == 1 ? '1 year old' : '$n years old');
  String born(int y) => _('เกิด $y', 'born $y');

  /// "อายุ 31 ปี · เกิด 1995", or just the birth year for someone who has
  /// passed away. Null without a birth year.
  String? ageLine({required int? birthYear, required int? age, required bool alive}) {
    if (birthYear == null) return null;
    if (!alive || age == null) return born(birthYear);
    return '${this.age(age)} · ${born(birthYear)}';
  }
  String get photo => _('รูปภาพ', 'Photo');
  String get pickPhoto => _('เลือกรูป', 'Choose photo');
  String get takePhoto => _('ถ่ายรูป', 'Take photo');
  String get removePhoto => _('ลบรูป', 'Remove photo');
  String get addRelative => _('เพิ่มญาติ', 'Add a relative');
  String get father => _('พ่อ', 'Father');
  String get mother => _('แม่', 'Mother');
  String get spouse => _('คู่สมรส', 'Spouse');
  String get otherParent => _('พ่อ/แม่อีกคนของเด็ก', "The child's other parent");
  String get unknown => _('ไม่ระบุ', 'Not set');
  String get son => _('ลูกชาย', 'Son');
  String get daughter => _('ลูกสาว', 'Daughter');
  String get brother => _('พี่/น้องชาย', 'Brother');
  String get sister => _('พี่/น้องสาว', 'Sister');
  String get setAsMe => _('ตั้งเป็น "ฉัน"', 'Set as "me"');
  String get delete => _('ลบคนนี้', 'Delete person');
  String get save => _('บันทึก', 'Save');
  String get cancel => _('ยกเลิก', 'Cancel');
  String get confirmDelete => _('ลบคนนี้ออกจากต้นไม้?', 'Remove this person from the tree?');
  String get newPerson => _('ชื่อเล่น', 'Nickname');
  String get iCallThem => _('ฉันเรียกว่า', 'I call them');
  String get notConnected => _('ยังไม่เชื่อมกับ "ฉัน"', 'Not linked to "me" yet');
  String get approxHainan => _('~ เสียงใกล้เคียง (สำเนียงต่างกันตามพื้นที่) · ? ยังไม่มีแหล่งอ้างอิงยืนยัน · — ไม่พบคำเรียก',
      '~ approximate reading (varies by area) · ? not confirmed by a source · — no known term');

  // Languages of terms
  String get thai => _('ไทย', 'Thai');
  String get teochew => _('แต้จิ๋ว', 'Teochew');
  String get hainan => _('ไหหลำ', 'Hainanese');
  String get all => _('ทั้งหมด', 'All');

  // Quiz
  String get chooseLevel => _('เลือกด่าน', 'Choose a level');
  String get quizLang => _('ตอบเป็นภาษา', 'Answer in');
  String level(int n) => _('ด่าน $n', 'Level $n');
  List<String> get levelNames => th
      ? ['ครอบครัวใกล้ชิด', 'ญาติฝั่งพ่อ', 'ญาติฝั่งแม่', 'เขย สะใภ้ และหลาน', 'ลำดับพี่น้อง']
      : ['Close family', "Father's side", "Mother's side", 'In-laws & nephews', 'Birth order'];
  String get locked => _('ล็อกอยู่ ผ่านด่านก่อนหน้าก่อน', 'Locked: clear the previous level first');
  String get whatDoYouCall => _('คุณเรียกคนนี้ว่าอะไร?', 'What do you call them?');
  String get correct => _('ถูกต้อง!', 'Correct!');
  String get wrong => _('ยังไม่ถูก', 'Not quite');
  String answerWas(String a) => _('คำตอบคือ $a', 'The answer is $a');
  String get next => _('ต่อไป', 'Next');
  String get finish => _('ดูผล', 'See results');
  String get levelComplete => _('จบด่าน!', 'Level complete!');
  String get levelUp => _('ปลดล็อกด่านใหม่!', 'New level unlocked!');
  String scoreOf(int c, int t) => _('ตอบถูก $c จาก $t ข้อ', '$c of $t correct');
  String get playAgain => _('เล่นอีกครั้ง', 'Play again');
  String get backToMap => _('กลับไปที่แผนที่', 'Back to map');
  String get newCard => _('ได้การ์ดใหม่!', 'New card!');
  String get newBadge => _('ได้เหรียญรางวัลใหม่!', 'New badge!');
  String get streak => _('ติดกัน', 'streak');
  String get notEnough =>
      _('ยังมีญาติในต้นไม้ไม่พอสำหรับด่านนี้ เพิ่มญาติอีกหน่อยนะ',
          'Not enough relatives in your tree for this level yet. Add a few more.');

  // Collection / glossary
  String cardsCount(int a, int b) => _('สะสมแล้ว $a / $b ใบ', '$a / $b collected');
  String get tapToFlip => _('แตะเพื่อพลิกการ์ด', 'Tap a card to flip it');
  String get search => _('ค้นหา…', 'Search…');

  // Settings
  String get language => _('ภาษาของแอป', 'App language');
  String get termLanguage => _('แสดงคำเรียกเป็น', 'Show kinship terms in');
  String get sound => _('เสียงประกอบ', 'Sound effects');
  String get reduceMotion => _('ลดการเคลื่อนไหว', 'Reduce motion');
  String get darkMode => _('โหมดกลางคืน', 'Night mode');
  String get exportJson => _('ส่งออกต้นไม้ (JSON)', 'Export tree (JSON)');
  String get importJson => _('นำเข้าต้นไม้ (JSON)', 'Import tree (JSON)');
  String get copiedJson => _('คัดลอก JSON ไปยังคลิปบอร์ดแล้ว', 'JSON copied to clipboard');
  String get saved => _('บันทึกไฟล์แล้ว', 'File saved');
  String get imported => _('นำเข้าเรียบร้อย', 'Imported');
  String get importFailed => _('ไฟล์ไม่ถูกต้อง', 'Invalid file');
  String get resetProgress => _('รีเซ็ตความคืบหน้าเกม', 'Reset game progress');
  String get resetFamily => _('ลบต้นไม้ครอบครัวทั้งหมด', 'Delete the whole family tree');
  String get areYouSure => _('แน่ใจหรือไม่? ย้อนกลับไม่ได้', "Are you sure? This can't be undone.");
  String get confirm => _('ยืนยัน', 'Confirm');
  String get pasteJson => _('วาง JSON ที่นี่', 'Paste JSON here');

  // Badges
  String badgeName(String id) => switch (id) {
        'first' => _('ก้าวแรก', 'First Step'),
        'streak5' => _('ไฟลุก!', 'On Fire!'),
        'streak10' => _('มังกรทอง', 'Golden Dragon'),
        'paternal' => _('เจ้าแห่งอาแปะ', 'Master of อาแปะ'),
        'maternal' => _('ขวัญใจอากู๋', "อากู๋'s Favorite"),
        'hainan' => _('ไหหลำ Pro', 'Hainanese Pro'),
        'collector' => _('นักสะสม', 'Collector'),
        'builder' => _('นักปลูกต้นไม้', 'Tree Planter'),
        'allstars' => _('ดาวครบทุกด่าน', 'All-Star'),
        _ => id,
      };
  String badgeDesc(String id) => switch (id) {
        'first' => _('ตอบถูกข้อแรก', 'Answer your first question right'),
        'streak5' => _('ตอบถูกติดกัน 5 ข้อ', '5 correct in a row'),
        'streak10' => _('ตอบถูกติดกัน 10 ข้อ', '10 correct in a row'),
        'paternal' => _('ได้ 3 ดาวในด่านญาติฝั่งพ่อ', '3 stars on the father\'s-side level'),
        'maternal' => _('ได้ 3 ดาวในด่านญาติฝั่งแม่', '3 stars on the mother\'s-side level'),
        'hainan' => _('ตอบภาษาไหหลำถูก 20 ข้อ', '20 correct answers in Hainanese'),
        'collector' => _('สะสมการ์ดครบ 15 ใบ', 'Collect 15 cards'),
        'builder' => _('เพิ่มญาติ 10 คนในต้นไม้ของคุณ', 'Add 10 people to your tree'),
        'allstars' => _('ได้ 3 ดาวทุกด่าน', '3 stars on every level'),
        _ => '',
      };
}
