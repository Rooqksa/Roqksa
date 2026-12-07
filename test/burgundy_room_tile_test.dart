// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_photo.dart';
import 'package:roqksa/widgets/burgundy_room_tile.dart';
import 'package:roqksa/screens/room_photo_editor_screen.dart';
import 'package:roqksa/widgets/room_title_card.dart';

void main() {
  testWidgets('featured burgundy card is readable and opens at phone width', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SizedBox(
              width: 320,
              child: BurgundyRoomTile(
                room: const {},
                title: 'اسم غرفة خاص طويل للاختبار على شاشة الجوال',
                featured: true,
                onOpen: () => opened = true,
              ),
            ),
          ),
        ),
      ),
    );

    final action = find.text('دخول الغرفة');
    expect(action, findsOneWidget);
    await tester.tap(action);
    expect(opened, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('portrait room photo fits inside the safe part of the diagonal', (
    tester,
  ) async {
    final portrait = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAYCAIAAABIuytHAAAAFklEQVR4nGP8z4AdMOEQ'
      'H5UYlSBCAgCPXwEvnPknRwAAAABJRU5ErkJggg==',
    );
    Future<void> showPhoto({RoomPhotoFraming? framing}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: BurgundyRoomTile(
              room: {'photoBytes': Blob(portrait)},
              title: 'غرفتي',
              featured: true,
              photoFraming: framing,
              onOpen: () {},
            ),
          ),
        ),
      ),
    );

    await showPhoto();
    final backing = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is MemoryImage && widget.fit == BoxFit.cover,
    );
    final fullBleed = tester.widget<Image>(backing);
    expect(fullBleed.alignment, Alignment(0, -RoomPhotoFraming.featured.y / 100));

    final pane = find.byType(ClipPath);
    final bounds = tester.getRect(pane);
    expect(bounds.width, closeTo(320 * .61, 1));
    expect(tester.getRect(backing), bounds);

    await showPhoto(framing: const RoomPhotoFraming(fill: false));
    final fitted = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is MemoryImage && widget.fit == BoxFit.contain,
    );
    expect(tester.getRect(backing), tester.getRect(pane));
    expect(tester.getRect(fitted).left, greaterThan(bounds.left + bounds.width * .26));
    expect(tester.takeException(), isNull);
  });


  testWidgets('room owner can save the selected photo scale', (tester) async {
    RoomPhotoFraming? result;
    final portrait = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAYCAIAAABIuytHAAAAFklEQVR4nGP8z4AdMOEQ'
      'H5UYlSBCAgCPXwEvnPknRwAAAABJRU5ErkJggg==',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => RoomPhotoEditorScreen(
                    room: {'photoBytes': Blob(portrait)},
                    title: 'غرفتي',
                    onSave: (framing) async {
                      result = framing;
                    },
                  ),
                ),
              ),
              child: const Text('فتح'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('تكبير الصورة'));
    await tester.pump();
    await tester.tap(find.byTooltip('تحريك الصورة للأعلى'));
    await tester.pump();
    expect(find.text('حجم الصورة 110٪'), findsOneWidget);
    await tester.tap(find.byTooltip('تحريك الصورة للأسفل'));
    await tester.pump();
    await tester.tap(find.byTooltip('تحريك الصورة لليسار'));
    await tester.pump();
    await tester.tap(find.byTooltip('تحريك الصورة لليمين'));
    await tester.pump();
    await tester.tap(find.byTooltip('تحريك الصورة لليمين'));
    await tester.pump();

    final previewGesture = tester.widget<GestureDetector>(
      find.byWidgetPredicate(
        (widget) => widget is GestureDetector && widget.onScaleUpdate != null,
      ),
    );
    previewGesture.onScaleStart!(ScaleStartDetails());
    previewGesture.onScaleUpdate!(ScaleUpdateDetails(scale: 1.5));
    await tester.pump();
    expect(find.text('حجم الصورة 165٪'), findsOneWidget);

    await tester.tap(find.byTooltip('حفظ'));
    await tester.pumpAndSettle();
    expect(result?.zoom, 165);
    expect(result?.x, 15);
    expect(result?.y, RoomPhotoFraming.featured.y);
    expect(result?.fill, isTrue);
  });


  testWidgets('the room header photo opens its own editor action', (tester) async {
    var photoOpened = false;
    var settingsOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoomTitleCard(
            name: 'غرفتي',
            onEdit: () => settingsOpened = true,
            onEditPhoto: () => photoOpened = true,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('ضبط صورة الغرفة'));
    expect(photoOpened, isTrue);
    expect(settingsOpened, isFalse);
  });

}
