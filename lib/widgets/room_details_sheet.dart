// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../services/tribe_service.dart';
import 'room_tribe_design.dart';

class RoomDetailsSheet extends StatefulWidget {
  const RoomDetailsSheet({
    super.key,
    required this.title,
    required this.number,
    required this.level,
    required this.thumbnail,
    required this.tribe,
    required this.memberCount,
    required this.members,
    required this.following,
    required this.onFollow,
    required this.onMembers,
    required this.onTribe,
    this.onCopy,
    this.onSettings,
    this.onInvite,
    this.seatingRule = 'بموافقة المضيف',
    this.description,
  });

  final String title;
  final String? number;
  final int level;
  final Widget thumbnail;
  final Tribe? tribe;
  final int memberCount;
  final List<Widget> members;
  final Stream<bool>? following;
  final Future<void> Function(bool) onFollow;
  final VoidCallback onMembers;
  final ValueChanged<String> onTribe;
  final VoidCallback? onCopy;
  final VoidCallback? onSettings;
  final VoidCallback? onInvite;
  final String seatingRule;
  final String? description;

  @override
  State<RoomDetailsSheet> createState() => _RoomDetailsSheetState();
}

class _RoomDetailsSheetState extends State<RoomDetailsSheet> {
  bool _saving = false;

  Future<void> _follow(bool following) async {
    setState(() => _saving = true);
    try {
      await widget.onFollow(following);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديث متابعة الروم.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.vertical(top: Radius.circular(26));
    final tribe = widget.tribe;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: roomTribeSurface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: roomTribeBackground,
            borderRadius: radius,
            border: Border.all(color: roomTribeBorder),
          ),
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: roomTribeInk),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 5,
                        decoration: BoxDecoration(
                          color: const Color(0xFF783F48),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'معلومات الغرفة',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        widget.thumbnail,
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (widget.number case final number?)
                                InkWell(
                                  onTap: widget.onCopy,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 5,
                                    ),
                                    child: Text('رقم الروم: $number'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: roomTribeBorder),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Row(
                        children: [
                          if (tribe != null)
                            Expanded(
                              child: InkWell(
                                onTap: () => widget.onTribe(tribe.id),
                                child: DecoratedBox(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF47111A),
                                        Color(0xFF871F29),
                                        Color(0xFF3D0A12),
                                      ],
                                    ),
                                    border: Border(
                                      left: BorderSide(color: roomTribeGold),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Row(
                                      children: [
                                        const RoomTribeShield(size: 43),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            tribe.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 6,
                              ),
                              child: Text(
                                'المستوى ${widget.level}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(color: roomTribeBorder),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        'الأعضاء (${widget.memberCount})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      trailing: TextButton(
                        onPressed: widget.onMembers,
                        child: const Text('عرض الأعضاء'),
                      ),
                    ),
                    if (widget.members.isNotEmpty)
                      SizedBox(
                        height: 87,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final member in widget.members)
                              SizedBox(width: 62, child: member),
                          ],
                        ),
                      )
                    else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text('لا يوجد أعضاء ظاهرون حالياً.'),
                      ),
                    const Divider(color: roomTribeBorder),
                    const Text(
                      'قواعد الغرفة',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.event_seat_outlined),
                      title: const Text('من يمكنه الجلوس'),
                      trailing: Text(widget.seatingRule),
                    ),
                    if (widget.description case final description?
                        when description.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(description),
                      ),
                    if (widget.following case final following?)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: StreamBuilder<bool>(
                          stream: following,
                          builder: (context, snapshot) => RoomTribeAction(
                            label: _saving
                                ? 'جارٍ الحفظ…'
                                : snapshot.hasError
                                ? 'تعذر تحميل المتابعة'
                                : snapshot.data == true
                                ? 'إلغاء المتابعة'
                                : 'متابعة',
                            onPressed: _saving || !snapshot.hasData
                                ? null
                                : () => _follow(!snapshot.data!),
                          ),
                        ),
                      ),
                    if (widget.onSettings != null || widget.onInvite != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            if (widget.onSettings != null)
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: widget.onSettings,
                                  icon: const Icon(
                                    Icons.settings_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('إعدادات الغرفة'),
                                ),
                              ),
                            if (widget.onSettings != null &&
                                widget.onInvite != null)
                              const SizedBox(width: 8),
                            if (widget.onInvite != null)
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: widget.onInvite,
                                  icon: const Icon(
                                    Icons.person_add_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('دعوة'),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
