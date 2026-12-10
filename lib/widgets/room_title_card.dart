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

  static const _textShadow = [Shadow(color: Colors.black, blurRadius: 5)];

  @override
  Widget build(BuildContext context) {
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
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 8, 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onEditPhoto == null)
                  thumbnail
                else
                  Tooltip(
                    message: 'ضبط صورة الغرفة',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onEditPhoto,
                      child: thumbnail,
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
                          shadows: _textShadow,
                        ),
                      ),
                      if (number case final roomNumber?) ...[
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Tooltip(
                            message: 'نسخ معرّف الروم',
                            child: InkWell(
                              onTap: onCopy,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  textDirection: TextDirection.ltr,
                                  children: [
                                    const Icon(
                                      Icons.copy_outlined,
                                      size: 12,
                                      color: Color(0xFFF9E7ED),
                                      shadows: _textShadow,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'ID $roomNumber',
                                      textDirection: TextDirection.ltr,
                                      style: const TextStyle(
                                        color: Color(0xFFF9E7ED),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        shadows: _textShadow,
                                      ),
                                    ),
                                  ],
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
    );
  }
}
