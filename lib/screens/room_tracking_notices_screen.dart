// ignore_for_file: deprecated_member_use

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/room_tracking_service.dart';
import '../widgets/friend_presence.dart';
import '../widgets/room_tracking_panel.dart';

typedef TrackingRequest = QueryDocumentSnapshot<Map<String, dynamic>>;

class RoomTrackingNoticesScreen extends StatelessWidget {
  const RoomTrackingNoticesScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(title: const Text('الإشعارات')),
      body: RoomTrackingRequests(
        uid: uid,
        builder: (context, requests) {
          if (requests.hasError) {
            return const Center(child: Text('تعذر تحميل طلبات التتبّع.'));
          }
          if (!requests.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = requests.data!;
          if (docs.isEmpty) {
            return const Center(child: Text('لا توجد طلبات تتبّع جديدة.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, index) => const SizedBox(height: 6),
            itemBuilder: (_, index) => _TrackingNotice(
              key: ValueKey(docs[index].id),
              uid: uid,
              request: docs[index],
            ),
          );
        },
      ),
    ),
  );
}

class RoomTrackingRequests extends StatefulWidget {
  const RoomTrackingRequests({
    super.key,
    required this.uid,
    required this.builder,
  });

  final String uid;
  final AsyncWidgetBuilder<List<TrackingRequest>> builder;

  @override
  State<RoomTrackingRequests> createState() => _RoomTrackingRequestsState();
}

class _RoomTrackingRequestsState extends State<RoomTrackingRequests> {
  final _service = RoomTrackingService();
  late final _settings = _service
      .profile(widget.uid)
      .snapshots(includeMetadataChanges: true);
  Stream<List<TrackingRequest>>? _requests;
  int? _version;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _settings,
    builder: (context, settings) {
      if (settings.hasError) {
        return widget.builder(
          context,
          AsyncSnapshot.withError(ConnectionState.done, settings.error!),
        );
      }
      if (settings.data?.metadata.isFromCache != false) {
        return widget.builder(context, const AsyncSnapshot.waiting());
      }
      final data = settings.data?.data();
      if (_service.mode(data) != RoomTrackingMode.request) {
        return widget.builder(
          context,
          const AsyncSnapshot.withData(ConnectionState.active, []),
        );
      }
      final version = _service.version(data);
      if (_version != version) {
        _version = version;
        _requests = _service.requests(widget.uid, version).map((result) {
          final docs = result.docs.toList();
          docs.sort((a, b) => _requestedAt(b).compareTo(_requestedAt(a)));
          return docs;
        });
      }
      return StreamBuilder(
        key: ValueKey(version),
        stream: _requests,
        builder: widget.builder,
      );
    },
  );
}

int _requestedAt(TrackingRequest request) =>
    (request.data()['requestedAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;

class _TrackingNotice extends StatefulWidget {
  const _TrackingNotice({super.key, required this.uid, required this.request});

  final String uid;
  final TrackingRequest request;

  @override
  State<_TrackingNotice> createState() => _TrackingNoticeState();
}

class _TrackingNoticeState extends State<_TrackingNotice> {
  final _service = RoomTrackingService();
  late final _profile = _service.profile(widget.request.id).get();

  Future<void> _showRequest(String name) => showDialog<void>(
    context: context,
    builder: (dialogContext) {
      var busy = false;
      return StatefulBuilder(
        builder: (context, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: Dialog(
            child: RoomTrackingRequestCard(
              name: name,
              onRespond: busy
                  ? null
                  : (allow) async {
                      setDialogState(() => busy = true);
                      try {
                        await _service.respond(
                          widget.uid,
                          widget.request.id,
                          allow: allow,
                        );
                        if (dialogContext.mounted)
                          Navigator.of(dialogContext).pop();
                      } catch (_) {
                        if (dialogContext.mounted) {
                          setDialogState(() => busy = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(content: Text('تعذر تحديث الطلب.')),
                          );
                        }
                      }
                    },
            ),
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _profile,
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final name = data?['displayName'] as String? ?? 'عضو همس الخليج';
      final photo = data?['photoUrl'] as String?;
      final date = (widget.request.data()['requestedAt'] as Timestamp?)
          ?.toDate();
      return Card(
        child: ListTile(
          leading: Badge(
            child: CircleAvatar(
              foregroundImage: photo != null && photo.isNotEmpty
                  ? NetworkImage(photo)
                  : null,
              child: const Icon(Icons.person_outline),
            ),
          ),
          title: Text(
            '$name يطلب تتبّعك',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('طلب تتبّع الغرف العامة'),
              if (date != null)
                Text(formatElapsed(DateTime.now().difference(date))),
              TextButton(
                onPressed: () => _showRequest(name),
                child: const Text('عرض الطلب'),
              ),
            ],
          ),
          onTap: () => _showRequest(name),
        ),
      );
    },
  );
}
