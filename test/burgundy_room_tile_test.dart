// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roqksa/services/room_photo.dart';
import 'package:roqksa/widgets/burgundy_room_tile.dart';
import 'package:roqksa/widgets/room_photo_framing_dialog.dart';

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
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: BurgundyRoomTile(
              room: {'photoBytes': Blob(portrait)},
              title: 'غرفتي',
              featured: true,
              photoFraming: const RoomPhotoFraming(zoom: 100),
              onOpen: () {},
            ),
          ),
        ),
      ),
    );

    final image = find.byWidgetPredicate(
      (widget) => widget is Image && widget.image is MemoryImage,
    );
    expect(tester.widget<Image>(image).fit, BoxFit.contain);
    final bounds = tester.getRect(find.byType(ClipPath));
    expect(tester.getRect(image).left, greaterThan(bounds.left + bounds.width * .19));
    expect(tester.takeException(), isNull);
  });


  testWidgets('room owner can save the selected photo scale', (tester) async {
    RoomPhotoFraming? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<RoomPhotoFraming>(
                  context: context,
                  builder: (_) => const RoomPhotoFramingDialog(
                    room: {},
                    title: 'غرفتي',
                  ),
                );
              },
              child: const Text('فتح'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('فتح'));
    await tester.pumpAndSettle();
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(172);
    await tester.pump();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(result?.zoom, 172);
  });

}
