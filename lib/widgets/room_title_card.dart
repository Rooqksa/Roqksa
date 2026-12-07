// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/room_photo.dart';
import 'room_thumbnail.dart';

class RoomTitleCard extends StatelessWidget {
  const RoomTitleCard({
    super.key,
    required this.name,
    this.number,
    this.photoBytes,
    this.photoUrl,
    this.onEdit,
    this.onEditPhoto,
    this.photoFraming,
    this.onCopy,
  });

  final String name;
  final String? number;
  final Uint8List? photoBytes;
  final String? photoUrl;
  final VoidCallback? onEdit;
  final VoidCallback? onEditPhoto;
  final RoomPhotoFraming? photoFraming;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    const borderRadius = BorderRadius.all(Radius.circular(32));
    final thumbnail = RoomThumbnail(
      bytes: photoBytes,
      url: photoUrl,
      size: number == null ? 36 : 42,
      radius: number == null ? 18 : 21,
      color: const Color(0xFF441324),
      framing: photoFraming,
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: const Color(0xFF2B0714),
        shape: const RoundedRectangleBorder(borderRadius: borderRadius),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            border: Border.all(color: const Color(0xFFAE4164)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF960D42), Color(0xFF540A29), Color(0xFF220810)],
              stops: [0, .38, .94],
            ),
          ),
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onEdit,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 13, 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: Color(0xFFC76B75),
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(1),
                      child: onEditPhoto == null
                          ? thumbnail
                          : Tooltip(
                              message: 'ضبط صورة الغرفة',
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: onEditPhoto,
                                child: thumbnail,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFF4F5),
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        if (number case final roomNumber?) ...[
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Material(
                              color: const Color(0xFF310B19),
                              shape: const StadiumBorder(
                                side: BorderSide(color: Color(0xFF79304A)),
                              ),
                              child: Tooltip(
                                message: 'نسخ معرّف الروم',
                                child: InkWell(
                                  customBorder: const StadiumBorder(),
                                  onTap: onCopy,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      textDirection: TextDirection.ltr,
                                      children: [
                                        const Icon(
                                          Icons.copy_outlined,
                                          size: 12,
                                          color: Color(0xFFF9E7ED),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          'ID $roomNumber',
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                            color: Color(0xFFF9E7ED),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
