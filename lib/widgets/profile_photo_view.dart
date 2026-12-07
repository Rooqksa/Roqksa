// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../services/profile_photo_service.dart';
import '../services/room_photo.dart';

class ProfilePhotoView extends StatefulWidget {
  const ProfilePhotoView({super.key, required this.uid, required this.fallback});

  final String uid;
  final Widget fallback;

  @override
  State<ProfilePhotoView> createState() => _ProfilePhotoViewState();
}

class _ProfilePhotoViewState extends State<ProfilePhotoView> {
  static const _photos = ProfilePhotoService();
  late final _photo = _photos.watchPhoto(widget.uid);
  late final _policy = _photos.watchPolicy();
  late final _subscription = _photos.watchSubscription(widget.uid);

  @override
  Widget build(BuildContext context) {
    if (Firebase.apps.isEmpty) return widget.fallback;
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _photo,
      builder: (context, snapshot) {
        final still = snapshot.data?['still'];
        final animation = snapshot.data?['animation'];
        if (still is! Blob) return widget.fallback;
        final staticPhoto = _StaticProfilePhoto(
          bytes: still.bytes,
          fallback: widget.fallback,
        );
        if (animation is! Blob) return staticPhoto;
        final animatedPhoto = Image.memory(
          animation.bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, error, stack) => staticPhoto,
        );
        return StreamBuilder<ProfilePhotoPolicy>(
          stream: _policy,
          builder: (context, policy) {
            if (policy.data == null) return staticPhoto;
            if (!policy.data!.paid) return animatedPhoto;
            return StreamBuilder<bool>(
              stream: _subscription,
              builder: (context, sub) => sub.data == true ? animatedPhoto : staticPhoto,
            );
          },
        );
      },
    );
  }
}

class _StaticProfilePhoto extends StatefulWidget {
  const _StaticProfilePhoto({required this.bytes, required this.fallback});

  final Uint8List bytes;
  final Widget fallback;

  @override
  State<_StaticProfilePhoto> createState() => _StaticProfilePhotoState();
}

class _StaticProfilePhotoState extends State<_StaticProfilePhoto> {
  late Future<Uint8List> _image = prepareRoomPhoto(widget.bytes);

  @override
  void didUpdateWidget(covariant _StaticProfilePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bytes != oldWidget.bytes) _image = prepareRoomPhoto(widget.bytes);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _image,
    builder: (context, snapshot) => switch (snapshot.data) {
      final bytes? => Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, error, stack) => widget.fallback,
      ),
      null => widget.fallback,
    },
  );
}
