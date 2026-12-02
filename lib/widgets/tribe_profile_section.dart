// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../screens/tribe_screen.dart';
import '../services/tribe_service.dart';
import 'tribe_controls.dart';

class TribeProfileSection extends StatefulWidget {
  const TribeProfileSection({super.key, required this.uid, this.canCreate = false, this.compact = false, this.roomHeader = false, this.onOpenTribe});

  final String uid;
  final bool canCreate;
  final bool compact;
  final bool roomHeader;
  final Future<void> Function(String id)? onOpenTribe;

  @override
  State<TribeProfileSection> createState() => _TribeProfileSectionState();
}

class _TribeProfileSectionState extends State<TribeProfileSection> {
  final _service = const TribeService();
  late Future<Tribe?> _tribe = _service.forMember(widget.uid);

  @override
  void didUpdateWidget(covariant TribeProfileSection oldWidget) {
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
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (snapshot.hasError) {
          if (widget.compact) return const SizedBox.shrink();
          return TextButton(onPressed: _reload, child: const Text('إعادة تحميل القبيلة'));
        }
        final tribe = snapshot.data;
        if (tribe == null) {
          return widget.canCreate
              ? OutlinedButton.icon(
                  onPressed: () async {
                    if (await showTribeEditor(context) && mounted) _reload();
                  },
                  icon: const Icon(Icons.groups_outlined),
                  label: const Text('إنشاء قبيلة'),
                )
              : const SizedBox.shrink();
        }
        return Padding(
          padding: widget.compact ? EdgeInsets.zero : const EdgeInsets.only(top: 10),
          child: TribeBadge(
            tribe: tribe,
            leader: tribe.leaderUid == widget.uid,
            compact: widget.compact,
            roomHeader: widget.roomHeader,
            onTap: () async {
              final open = widget.onOpenTribe;
              if (open != null) {
                await open(tribe.id);
              } else {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => TribeScreen(id: tribe.id),
                ));
              }
              _reload();
            },
          ),
        );
      },
    );
  }
}

