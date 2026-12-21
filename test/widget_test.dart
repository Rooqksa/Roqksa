// ignore_for_file: deprecated_member_use
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/main.dart';
import 'package:roqksa/screens/account_settings_screen.dart';
import 'package:roqksa/services/remembered_accounts.dart';
import 'package:roqksa/screens/profile_screen.dart';
import 'package:roqksa/widgets/roqksa_palette.dart';
import 'package:roqksa/screens/game_screen.dart';
import 'package:roqksa/screens/room_screen.dart';
import 'package:roqksa/screens/home_screen.dart';
import 'package:roqksa/services/room_photo.dart';
import 'package:roqksa/widgets/room_title_card.dart';

void main() {
  test('a room photo larger than 12 MiB is resized for storage', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const width = 2200;
    const height = 2000;
    const rowBytes = width * 3;
    final image = Uint8List(54 + rowBytes * height);
    final header = ByteData.sublistView(image);
    header.setUint16(0, 0x4D42, Endian.little);
    header.setUint32(2, image.length, Endian.little);
    header.setUint32(10, 54, Endian.little);
    header.setUint32(14, 40, Endian.little);
    header.setUint32(18, width, Endian.little);
    header.setUint32(22, height, Endian.little);
    header.setUint16(26, 1, Endian.little);
    header.setUint16(28, 24, Endian.little);
    header.setUint32(34, rowBytes * height, Endian.little);

    expect(image.length, greaterThan(12 * 1024 * 1024));
    final result = await prepareRoomPhoto(image);
    expect(result.length, lessThanOrEqualTo(64 * 1024));
    final codec = await ui.instantiateImageCodec(result);
    final frame = await codec.getNextFrame();
    try {
      expect(frame.image.width, 112);
      expect(frame.image.height, 102);
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  });

  testWidgets('minimizing a room keeps its screen alive while browsing the account', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.tap(find.byTooltip('البحث'));
    await tester.pumpAndSettle();
    const room = 'سوالف آخر الليل';
    await tester.tap(find.text(room));
    await tester.pumpAndSettle();
    final roomFinder = find.byType(RoomScreen, skipOffstage: false);
    final roomState = tester.state(roomFinder);
    await tester.enterText(find.descendant(of: roomFinder, matching: find.byType(TextField)), 'رسالة قبل التصغير');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('مغادرة الغرفة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تصغير ومواصلة الاستماع'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomScreen), findsNothing);
    expect(tester.state(roomFinder), same(roomState));
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    final miniRoom = find.byTooltip('فتح الروم: $room');
    expect(miniRoom, findsOneWidget);
    final size = tester.getSize(miniRoom);
    expect(size.width, size.height);

    final initial = tester.getTopLeft(miniRoom);
    await tester.drag(miniRoom, const Offset(100, -200));
    await tester.pumpAndSettle();
    final moved = tester.getTopLeft(miniRoom);
    expect(moved.dx, greaterThan(initial.dx));
    expect(moved.dy, lessThan(initial.dy));
    expect(find.byType(RoomScreen), findsNothing);

    await tester.drag(miniRoom, const Offset(-150, 600));
    await tester.pumpAndSettle();
    final clamped = tester.getTopLeft(miniRoom);
    expect(clamped.dx, initial.dx);
    expect(clamped.dy, greaterThan(moved.dy));
    expect(tester.getBottomRight(miniRoom).dy, lessThan(1000 - 58));

    await tester.tap(miniRoom);
    await tester.pumpAndSettle();
    expect(tester.state(roomFinder), same(roomState));
    expect(find.text('رسالة قبل التصغير'), findsOneWidget);
    await tester.tap(find.byTooltip('مغادرة الغرفة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مغادرة الغرفة'));
    await tester.pumpAndSettle();
    expect(roomFinder, findsNothing);
  });

  testWidgets('sign-in form blocks empty and invalid email input', (tester) async {
    await tester.pumpWidget(const RoqksaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الدخول بالبريد الإلكتروني'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'تسجيل الدخول'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();

    expect(find.text('أدخل بريداً إلكترونياً صحيحاً'), findsOneWidget);
    expect(find.text('كلمة المرور يجب أن تكون 6 أحرف على الأقل'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'not-an-email');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.widgetWithText(FilledButton, 'تسجيل الدخول'));
    await tester.pumpAndSettle();

    expect(find.text('أدخل بريداً إلكترونياً صحيحاً'), findsOneWidget);
  });

  testWidgets('account creation requires a display name', (tester) async {
    await tester.pumpWidget(const RoqksaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الدخول بالبريد الإلكتروني'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('ليس لديك حساب؟ إنشاء حساب جديد'));
    await tester.tap(find.text('ليس لديك حساب؟ إنشاء حساب جديد'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'إنشاء حساب'), findsOneWidget);
    // Keep the display name empty to verify its required-field validator.
    await tester.enterText(find.byType(TextFormField).at(1), '0501234567');
    await tester.enterText(find.byType(TextFormField).at(2), 'new@roqksa.app');
    await tester.enterText(find.byType(TextFormField).at(3), '123456');
    await tester.enterText(find.byType(TextFormField).at(4), '123456');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'إنشاء حساب'));
    await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
    await tester.pumpAndSettle();

    expect(find.text('اكتب اسماً من حرفين على الأقل'), findsOneWidget);
  });

  testWidgets('account creation requires matching password confirmation', (tester) async {
    await tester.pumpWidget(const RoqksaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('تسجيل الدخول بالبريد الإلكتروني'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('ليس لديك حساب؟ إنشاء حساب جديد'));
    await tester.tap(find.text('ليس لديك حساب؟ إنشاء حساب جديد'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'مستخدم جديد');
    await tester.enterText(find.byType(TextFormField).at(1), '0501234567');
    await tester.enterText(find.byType(TextFormField).at(2), 'new@roqksa.app');
    await tester.enterText(find.byType(TextFormField).at(3), '123456');
    await tester.enterText(find.byType(TextFormField).at(4), '654321');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'إنشاء حساب'));
    await tester.tap(find.widgetWithText(FilledButton, 'إنشاء حساب'));
    await tester.pumpAndSettle();

    expect(find.text('كلمتا المرور غير متطابقتين'), findsOneWidget);
  });

  testWidgets('account settings opens the switcher on a narrow phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const MaterialApp(
      home: AccountSettingsScreen(
        current: RememberedAccount(
          uid: 'member',
          email: 'member@example.com',
          name: 'نوف',
          memberId: '120045',
        ),
      ),
    ));
    await tester.scrollUntilVisible(find.text('تبديل الحساب'), 180);
    await tester.tap(find.text('تبديل الحساب'));
    await tester.pumpAndSettle();
    expect(find.text('نوف'), findsOneWidget);
    expect(find.textContaining('الحساب الحالي'), findsOneWidget);
    expect(find.text('إضافة حساب'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile editor validates a short display name', (tester) async {
    const palette = RoqksaPalette(
      'اختبار', Color(0xFF101820), Color(0xFF25313B), Color(0xFF99DDEE),
    );
    await tester.pumpWidget(const RoqksaPaletteScope(
      palette: palette,
      child: MaterialApp(home: Scaffold(body: ProfileScreen())),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('تعديل الملف الشخصي'));
    await tester.pumpAndSettle();

    final field = tester.element(find.byType(TextFormField).first);
    expect(Theme.of(field).inputDecorationTheme.fillColor, palette.field);
    expect(Theme.of(field).dialogTheme.backgroundColor, palette.panel);

    await tester.enterText(find.byType(TextFormField).first, 'س');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('الاسم يجب أن يكون حرفين على الأقل'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'مستخدم جديد');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('تعديل الملف الشخصي'), findsNothing);
  });

  testWidgets('the account follows page colors, fits a narrow screen and keeps its shortcuts', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const palette = RoqksaPalette(
      'اختبار', Color(0xFF101820), Color(0xFF25313B), Color(0xFF99DDEE),
    );
    await tester.pumpWidget(const RoqksaPaletteScope(
      palette: palette,
      child: MaterialApp(home: Scaffold(body: ProfileScreen())),
    ));
    await tester.pumpAndSettle();

    expect(find.text('حسابي'), findsOneWidget);
    expect(find.text('الهدايا المستلمة'), findsOneWidget);
    await tester.tap(find.text('الهدايا المستلمة'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول لعرض هدايا حسابك.'), findsOneWidget);
    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الزوار'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول لعرض زوار ملفك.'), findsOneWidget);
    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('محفظتي'));
    await tester.tap(find.text('محفظتي'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول لعرض رصيدك وطلبات الشحن.'), findsOneWidget);
    await tester.tap(find.text('حسناً'));
    await tester.pumpAndSettle();

    final more = find.text('المزيد من خيارات الحساب');
    await tester.scrollUntilVisible(more, 180);
    await tester.tap(more);
    await tester.pumpAndSettle();
    final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
    expect(sheet.backgroundColor, palette.panel);
    expect(find.text('المستوى'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('million quiz ends after the final question and can restart', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: GameScreen(gameName: 'من سيربح المليون؟', gameIndex: 5),
    ));

    expect(find.text('السؤال 1 من 5'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(OutlinedButton).first);
      await tester.pumpAndSettle();
    }

    expect(find.text('انتهت المسابقة!'), findsOneWidget);
    expect(find.text('السؤال 6'), findsNothing);

    await tester.tap(find.text('العب من جديد'));
    await tester.pumpAndSettle();
    expect(find.text('السؤال 1 من 5'), findsOneWidget);
  });



  testWidgets('game shortcuts open their expected controls', (tester) async {
    const games = [
      ('كيرم', 0, 'العب الكيرم في المتصفح'),
      ('لودو', 1, 'ارمِ النرد'),
      ('جاكارو مجنونة', 2, 'ارمِ النرد'),
      ('جاكارو عادية', 3, 'سجّل الدخول للعب جاكارو.'),
      ('كاندي', 4, 'تدريب ضد الكمبيوتر'),
      ('من سيربح المليون؟', 5, 'السؤال 1 من 5'),
      ('بلياردو 8 كرات', 7, 'العب البلياردو في المتصفح'),
    ];

    for (final game in games) {
      await tester.pumpWidget(MaterialApp(
        home: GameScreen(gameName: game.$1, gameIndex: game.$2),
      ));
      await tester.pumpAndSettle();

      if (game.$2 == 4) {
        expect(find.byKey(const ValueKey('candy-grid')), findsOneWidget);
      } else if (game.$2 == 0) {
        expect(find.text('مباراة الروم'), findsNothing);
      } else if (game.$2 == 3) {
        expect(find.text('جاكارو أونلاين · الشائع'), findsOneWidget);
      } else if (game.$2 == 7) {
        expect(find.textContaining('نسخة Polymatic'), findsNothing);
      } else {
        expect(find.text('نسخة تجريبية محلية'), findsOneWidget,
            reason: 'The local-play notice should appear in ${game.$1}.');
      }
      expect(find.text(game.$3), findsOneWidget,
          reason: 'The expected game control should appear in ${game.$1}.');
    }
  });

 
  testWidgets('created room applies its configured seat count', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
      home: RoomScreen(roomName: 'غرفة بثمانية مقاعد', initialSeatCount: 8),
    ));
    await tester.pumpAndSettle();

    expect(find.descendant(of: find.byTooltip('تخطيط المقاعد'), matching: find.text('8')),
        findsOneWidget);
  });

  testWidgets('the compact microphone grid leaves room for chat on a tall phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
      home: RoomScreen(roomName: 'غرفة الاختبار'),
    ));
    await tester.pumpAndSettle();

    final seats = find.byTooltip('مقعد فارغ');
    expect(seats, findsNWidgets(12));
    final bounds = [
      for (final seat in seats.evaluate()) tester.getRect(find.byWidget(seat.widget)),
    ];
    for (var index = 0; index < bounds.length; index++) {
      final seat = bounds[index];
      expect(seat.width, inInclusiveRange(64, 72));
      expect(seat.height, inInclusiveRange(72, 82));
      expect(bounds.skip(index + 1).any(seat.overlaps), isFalse);
    }
    final bar = find.byKey(const ValueKey('room-chat-bar'));
    final lastSeatBottom = bounds.map((seat) => seat.bottom).reduce((a, b) => a > b ? a : b);
    expect(tester.getTopLeft(bar).dy - lastSeatBottom, greaterThan(240));
    expect(tester.getCenter(find.text('S1')).dx, greaterThan(tester.getCenter(find.text('S2')).dx));
    expect(tester.getTopLeft(find.byTooltip('تخطيط المقاعد')).dy, greaterThanOrEqualTo(lastSeatBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sixteen-seat room lays out four RTL rows and its listeners and chat', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
      home: RoomScreen(roomName: 'باريس نجد', initialSeatCount: 16),
    ));
    await tester.pumpAndSettle();

    final grid = find.byKey(const ValueKey('room-sixteen-seat-grid'));
    final seats = find.descendant(of: grid, matching: find.byTooltip('مقعد فارغ'));
    expect(seats, findsNWidgets(16));
    final first = tester.getRect(seats.at(0));
    final second = tester.getRect(seats.at(1));
    final nextRow = tester.getRect(seats.at(4));
    expect(first.left - second.right, closeTo(6, .1));
    expect(first.top, second.top);
    expect(nextRow.left, first.left);
    expect(nextRow.top - first.bottom, closeTo(12, .1));
    expect(tester.getSize(find.byKey(const ValueKey('room-grid-portrait-0'))),
        const Size.square(58));

    final listeners = tester.getRect(find.byKey(const ValueKey('room-sixteen-listeners')));
    final chat = tester.getRect(find.byKey(const ValueKey('room-sixteen-chat')));
    expect(listeners.top, tester.getRect(seats.last).bottom);
    expect(listeners.height, 36);
    expect(chat.top, greaterThanOrEqualTo(listeners.bottom));
    expect(chat.height, inInclusiveRange(144, 844 * .38));
    expect(find.text('باريس نجد'), findsOneWidget);

    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(seats, findsNWidgets(16));
    expect(tester.takeException(), isNull);
  });

  testWidgets('room header and controls fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const name = 'غرفة روقكسا بعنوان أطول من عرض الشاشة الصغيرة';
    await tester.pumpWidget(MaterialApp(
      home: RoomScreen(
        roomName: name,
        onMinimize: () {},
        onMessages: () {},
      ),
    ));
    await tester.pumpAndSettle();

    final card = find.byKey(const ValueKey('room-title-card'));
    final title = tester.widget<Text>(
      find.descendant(of: card, matching: find.text(name)),
    );
    expect(tester.getSize(card).width, lessThan(240));
    expect(title.maxLines, 1);
    expect(title.overflow, TextOverflow.ellipsis);
    expect(find.byTooltip('مغادرة الغرفة'), findsOneWidget);
    expect(find.byTooltip('الرسائل'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNWidgets(12));
    expect(tester.takeException(), isNull);
  });

  testWidgets('circular seats leave space for phone chat and its keyboard', (tester) async {
    tester.view.physicalSize = const Size(390, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(const MaterialApp(
      home: RoomScreen(roomName: 'غرفة الاختبار', initialSeatCount: 8),
    ));
    await tester.pumpAndSettle();

    final seats = find.byTooltip('مقعد فارغ');
    expect(seats, findsNWidgets(8));
    final bounds = [
      for (final seat in seats.evaluate()) tester.getRect(find.byWidget(seat.widget)),
    ];
    for (var index = 0; index < bounds.length; index++) {
      final seat = bounds[index];
      expect(seat.bottom, lessThan(350));
      expect(bounds.skip(index + 1).any(seat.overlaps), isFalse);
    }

    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    final chatBar = find.byKey(const ValueKey('room-chat-bar'));
    expect(seats, findsNothing);
    expect(tester.getBottomLeft(chatBar).dy, lessThanOrEqualTo(300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('room title card puts its copyable ID under the name', (tester) async {
    var copies = 0;
    var edits = 0;
    const name = 'غرفة روقكسا بعنوان أطول من عرض المربع';
    const id = '48371952';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topRight,
          child: SizedBox(
            width: 180,
            child: RoomTitleCard(
              name: name,
              number: id,
              onCopy: () => copies++,
              onEdit: () => edits++,
            ),
          ),
        ),
      ),
    ));

    final card = find.byType(RoomTitleCard);
    final title = find.descendant(of: card, matching: find.text(name));
    final number = find.descendant(of: card, matching: find.text('ID $id'));
    expect(tester.getTopLeft(number).dy, greaterThan(tester.getBottomLeft(title).dy));
    expect(tester.takeException(), isNull);
    await tester.tap(number);
    expect(copies, 1);
    expect(edits, 0);
    await tester.tap(title);
    expect(edits, 1);
  });

  testWidgets('room chat bar keeps the approved order and still sends', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var messages = 0;
    await tester.pumpWidget(MaterialApp(
      home: RoomScreen(roomName: 'غرفة الاختبار', onMessages: () => messages++),
    ));
    await tester.pumpAndSettle();

    final bar = find.byKey(const ValueKey('room-chat-bar'));
    final composer = find.descendant(of: bar, matching: find.byType(TextField));
    final controls = [
      find.byTooltip('الرسائل'),
      find.byTooltip('الهدايا'),
      find.byTooltip('خيارات المحادثة'),
      composer,
      find.byTooltip('الرموز'),
      find.byTooltip('اختر مقعد مايك فارغاً'),
      find.byTooltip('إعادة توصيل صوت الروم'),
    ];
    for (var i = 1; i < controls.length; i++) {
      expect(tester.getCenter(controls[i]).dx, greaterThan(tester.getCenter(controls[i - 1]).dx));
    }
    await tester.tap(controls.first);
    expect(messages, 1);
    await tester.enterText(composer, 'رسالة تجربة الشريط');
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال إلى الروم'));
    await tester.pumpAndSettle();
    expect(find.text('رسالة تجربة الشريط'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('room controls separate seat entry from speaker playback', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(
      home: RoomScreen(roomName: 'غرفة الاختبار'),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('غرفة الاختبار'), findsOneWidget);
    expect(find.byTooltip('مستوى الروم'), findsOneWidget);
    expect(find.text('المستوى 1'), findsOneWidget);
    final mic = find.byWidgetPredicate((widget) =>
        widget is IconButton && widget.tooltip == 'اختر مقعد مايك فارغاً');
    expect(tester.widget<IconButton>(mic).onPressed, isNull);
    expect(find.byTooltip('إعادة توصيل صوت الروم'), findsOneWidget);

    await tester.tap(find.byTooltip('معلومات الغرفة'));
    await tester.pumpAndSettle();
    expect(find.text('معلومات الغرفة'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('خيارات المحادثة'));
    await tester.pumpAndSettle();
    expect(find.text('رقم الحظ'), findsOneWidget);
    expect(find.text('الألعاب'), findsOneWidget);
    await tester.tap(find.text('النرد'));
    await tester.pumpAndSettle();
    expect(find.textContaining('نتيجة النرد'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('اجلس'), findsOneWidget);
    await tester.tap(find.text('اجلس'));
    await tester.pumpAndSettle();
    expect(find.text('سجّل الدخول أولاً لاستخدام المايك.'), findsOneWidget);

    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).hideCurrentSnackBar();
    await tester.pumpAndSettle();


  });
 
}
