// ignore_for_file: deprecated_member_use

import 'page_colors.dart';
import 'package:flutter/material.dart';

import '../screens/tribe_screen.dart';
import '../services/tribe_service.dart';
import 'tribe_controls.dart';

class RoomTribeBadge extends StatefulWidget {
  const RoomTribeBadge({super.key, required this.uid, this.onOpenTribe});

  final String uid;
  final Future<void> Function(String id)? onOpenTribe;

  @override
  State<RoomTribeBadge> createState() => _RoomTribeBadgeState();
}

class _RoomTribeBadgeState extends State<RoomTribeBadge> {
  final _service = const TribeService();
  late Future<Tribe?> _tribe = _service.forMember(widget.uid);

  @override
  void didUpdateWidget(covariant RoomTribeBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) _tribe = _service.forMember(widget.uid);
  }

  void _reload() {
    if (mounted) setState(() => _tribe = _service.forMember(widget.uid));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Tribe?>(
      future: _tribe,
      builder: (context, snapshot) {
        final tribe = snapshot.data;
        if (snapshot.connectionState != ConnectionState.done || tribe == null) {
          return const SizedBox.shrink();
        }
        return TribeBadge(
          tribe: tribe,
          onTap: () async {
            final open = widget.onOpenTribe;
            if (open != null) {
              await open(tribe.id);
            } else {
              await Navigator.of(context).push(
                ThemedPageRoute<void>(page: 'TribeScreen',
                  builder: (_) => TribeScreen(id: tribe.id),
                ),
              );
            }
            _reload();
          },
        );
      },
    );
  }
}
