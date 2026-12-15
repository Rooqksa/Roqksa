import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'tribe_city_service.dart';

enum MarchMode { scout, attack }

class WorldCastle {
  const WorldCastle({
    required this.id,
    required this.name,
    required this.style,
    this.hallLevel,
    this.secondHallLevel,
    this.primaryId,
    this.equippedSkin,
    this.relocationTile,
    this.relocationSpent = 0,
  });

  WorldCastle.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc)
    : id = doc.id,
      name = doc.data()!['name'] as String,
      style = doc.data()!['castle'] as int,
      hallLevel = doc.data()!['hallLevel'] as int?,
      secondHallLevel = doc.data()!['secondHallLevel'] as int?,
      primaryId = null,
      equippedSkin = doc.data()!['skin'] as int?,
      relocationTile = doc.data()!['relocationTile'] as String?,
      relocationSpent = doc.data()!['relocationSpent'] as int? ?? 0;

  final String id;
  final String name;
  final int style;
  final int? hallLevel;
  final int? secondHallLevel;
  final String? primaryId;
  bool get secondary => primaryId != null;
  String get tribeId => primaryId ?? id;

  WorldCastle? get secondCastle {
    final level = secondHallLevel;
    if (level == null || level < 1) return null;
    return WorldCastle(
      id: '$id:second',
      primaryId: id,
      name: name,
      style: style,
      hallLevel: level,
    );
  }

  final int? equippedSkin;
  final String? relocationTile;
  final int relocationSpent;
}

class CastleFire {
  const CastleFire({
    required this.origin,
    required this.sentAt,
    required this.startedAt,
    this.battleVisibleAt,
    this.battleExpiresAt,
  });

  CastleFire.fromData(Map<String, dynamic> data)
    : origin = data['origin'] as String,
      sentAt = (data['sentAt'] as Timestamp).toDate(),
      startedAt = (data['startedAt'] as Timestamp).toDate(),
      battleVisibleAt = (data['visibleAt'] as Timestamp?)?.toDate(),
      battleExpiresAt = (data['expiresAt'] as Timestamp?)?.toDate();

  final String origin;
  final DateTime sentAt;
  final DateTime startedAt;

  final DateTime? battleVisibleAt;
  final DateTime? battleExpiresAt;

  DateTime get visibleAt =>
      battleVisibleAt ??
      sentAt.add(
        const Duration(
          seconds: TribeMarch.attackTravelSeconds + TribeMarch.impactSeconds,
        ),
      );

  DateTime get expiresAt =>
      battleExpiresAt ?? visibleAt.add(const Duration(hours: 3));

  bool activeAt(DateTime now) =>
      !now.isBefore(visibleAt) && now.isBefore(expiresAt);
}

class TribeMarch {
  TribeMarch.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc)
    : target = doc.data()!['target'] as String,
      mode = MarchMode.values.byName(doc.data()!['mode'] as String),
      sentAt = (doc.data()!['sentAt'] as Timestamp).toDate(),
      units = Map<String, int>.from(doc.data()!['units'] as Map),
      report = doc.data()!['report'] as Map<String, dynamic>?,
      victory = doc.data()!['victory'] as bool?,
      resolved = doc.data()!['state'] == 'resolved';

  TribeMarch.fromWorldAttack(Map<String, dynamic> data)
    : target = data['target'] as String,
      mode = MarchMode.attack,
      sentAt = (data['sentAt'] as Timestamp).toDate(),
      units = Map<String, int>.from(data['units'] as Map),
      report = null,
      victory = null,
      resolved = false;

  final String target;
  final MarchMode mode;
  final DateTime sentAt;
  final Map<String, int> units;
  final Map<String, dynamic>? report;
  final bool? victory;
  final bool resolved;

  static const attackTravelSeconds = 60;
  static const impactSeconds = 5;

  bool get isAttack => mode == MarchMode.attack;
  int get travelSeconds {
    if (!isAttack) return 20;
    final count = totalUnits;
    if (count <= 0) return attackTravelSeconds;
    final speed =
        (units['cavalry'] ?? 0) * 20 + (units['heavyCavalry'] ?? 0) * 10;
    return attackTravelSeconds - (speed / count).round();
  }

  int get totalUnits => units.values.fold(0, (total, count) => total + count);
  int elapsed(DateTime now) => now.difference(sentAt).inSeconds;

  double progressAt(DateTime now) =>
      (now.difference(sentAt).inMilliseconds / (travelSeconds * 1000)).clamp(
        0.0,
        1.0,
      );
  bool canReplace(DateTime now) => isAttack
      ? resolved && elapsed(now) >= 90
      : resolved || elapsed(now) >= 600;
}

class TribeWorldService {
  const TribeWorldService();

  FirebaseFirestore get _db => FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _castles =>
      _db.collection('worldCastles');
  CollectionReference<Map<String, dynamic>> get _worldMarches =>
      _db.collection('worldMarches');
  CollectionReference<Map<String, dynamic>> get _fires =>
      _db.collection('castleFires');
  DocumentReference<Map<String, dynamic>> _mission(String id) =>
      _db.doc('tribes/$id/game/mission');
  DocumentReference<Map<String, dynamic>> _city(String id) =>
      _db.doc('tribes/$id/game/city');

  Stream<List<WorldCastle>> castles() => _castles.snapshots().map(
    (event) => event.docs.map(WorldCastle.fromDoc).toList(),
  );

  Stream<WorldCastle?> castle(String id) => _castles
      .doc(id)
      .snapshots()
      .map((event) => event.exists ? WorldCastle.fromDoc(event) : null);

  Stream<TribeMarch?> march(String id) => _mission(id).snapshots().map(
    (event) => event.exists && event.data()!['sentAt'] is Timestamp
        ? TribeMarch.fromDoc(event)
        : null,
  );

  Stream<Map<String, TribeMarch>> worldAttacks() => _worldMarches
      .where(
        'sentAt',
        isGreaterThan: Timestamp.fromDate(
          DateTime.now().subtract(
            const Duration(
              seconds:
                  TribeMarch.attackTravelSeconds + TribeMarch.impactSeconds,
            ),
          ),
        ),
      )
      .snapshots()
      .map(
        (event) => {
          for (final doc in event.docs)
            if (doc.data()['sentAt'] is Timestamp)
              doc.id: TribeMarch.fromWorldAttack(doc.data()),
        },
      );

  Stream<Map<String, CastleFire>> castleFires() => _fires.snapshots().map(
    (event) => {
      for (final doc in event.docs)
        if (doc.data()['startedAt'] is Timestamp)
          doc.id: CastleFire.fromData(doc.data()),
    },
  );

  Future<void> extinguish(String id, CastleFire expected) async {
    await _db.runTransaction<void>((transaction) async {
      final ref = _fires.doc(id);
      final data = (await transaction.get(ref)).data();
      if (data == null) return;
      final current = CastleFire.fromData(data);
      if (current.origin != expected.origin ||
          current.sentAt != expected.sentAt ||
          current.startedAt != expected.startedAt) {
        throw StateError('تغيّرت حالة الحريق. حاول مرة أخرى.');
      }
      transaction.delete(ref);
    });
  }

  Future<void> register(String id, String name, int castle) async {
    await _db.runTransaction<void>((transaction) async {
      final city = (await transaction.get(_city(id))).data();
      if (city == null) throw StateError('أسّس المدينة أولاً.');
      final second = (await transaction.get(
        _db.doc('tribes/$id/game/secondCity'),
      )).data();
      transaction.set(_castles.doc(id), {
        'name': name,
        'castle': castle,
        'hallLevel': TribeCity.fromData(city).level(CityBuilding.hall),
        if (second != null)
          'secondHallLevel': TribeCity.fromData(second)
              .level(CityBuilding.hall),
      }, SetOptions(merge: true));
    });
  }

  Future<void> syncRanking(String id) async {
    final marker = _castles.doc(id);
    await _db.runTransaction<void>((transaction) async {
      final published = (await transaction.get(marker)).data();
      if (published == null) return;
      final city = (await transaction.get(_city(id))).data();
      if (city == null) return;
      final level = TribeCity.fromData(city).level(CityBuilding.hall);
      if (published['hallLevel'] != level) {
        transaction.update(marker, {'hallLevel': level});
      }
    });
  }

  Future<void> dispatch(
    String origin,
    String target,
    MarchMode mode, {
    Map<ArmyUnit, int>? troops,
  }) async {
    final mission = _mission(origin);
    final cityRef = _city(origin);
    await _db.runTransaction<void>((transaction) async {
      final Map<String, int> units;
      if (mode == MarchMode.attack) {
        final data = (await transaction.get(cityRef)).data();
        if (data == null) throw StateError('أسّس المدينة أولاً.');
        final city = TribeCity.fromData(data);
        const cost = CityStock(food: 15, wood: 0, stone: 0);
        if (city.totalUnits <= 0 || !city.stock.covers(cost)) {
          throw StateError('الهجوم يتطلب جيشاً مدرّباً و١٥ غذاء.');
        }
        if (troops == null || !troops.values.any((count) => count > 0)) {
          throw StateError('اختر وحدة واحدة على الأقل لإرسالها.');
        }
        if (troops.entries.any((entry) =>
            entry.value < 0 || entry.value > city.unitCount(entry.key))) {
          throw StateError('تغيّر عدد الوحدات المتاحة. أعد اختيار الجيش.');
        }
        units = {
          for (final entry in troops.entries)
            if (entry.value > 0) entry.key.name: entry.value,
        };
        transaction.set(_worldMarches.doc(origin), {
          'target': target,
          'units': units,
          'sentAt': FieldValue.serverTimestamp(),
        });
        transaction.update(cityRef, {
          'stock': city.stock.spend(cost).toData(),
          'action': 'march',
          'target': target,
        });
      } else {
        units = const {};
      }
      transaction.set(mission, {
        'target': target,
        'mode': mode.name,
        'units': units,
        'sentAt': FieldValue.serverTimestamp(),
        'state': 'marching',
      });
    });
  }

  Future<void> collect(String origin, TribeMarch expected) async {
    final mission = _mission(origin);
    if (!expected.isAttack) {
      await _db.runTransaction<void>((transaction) async {
        await _checkMission(transaction, mission, expected);
        final data = (await transaction.get(_city(expected.target))).data();
        if (data == null) throw StateError('القلعة غير متاحة.');
        final city = TribeCity.fromData(data);
        transaction.update(mission, {
          'state': 'resolved',
          'report': {'units': city.totalUnits, 'stock': city.stock.toData()},
        });
      });
      return;
    }
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();
    if (token == null) throw StateError('سجّل الدخول لاعتماد النتيجة.');
    final response = await http
        .post(
          Uri.https(
            'roqksa-agora.j222j2222.workers.dev',
            '/tribe-battles/resolve',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'origin': origin,
            'sentAt': expected.sentAt.millisecondsSinceEpoch,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body);
    if (response.statusCode != 200 || data is! Map || data['ok'] != true) {
      throw StateError(
        data is Map && data['error'] is String
            ? data['error'] as String
            : 'تعذّر اعتماد نتيجة المعركة.',
      );
    }
  }

  Future<void> _checkMission(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> ref,
    TribeMarch expected,
  ) async {
    final doc = await transaction.get(ref);
    if (!doc.exists) throw StateError('لا توجد حملة.');
    final current = TribeMarch.fromDoc(doc);
    if (current.resolved ||
        current.sentAt != expected.sentAt ||
        current.target != expected.target ||
        current.mode != expected.mode) {
      throw StateError('تغيّرت الحملة. حدّث الخريطة.');
    }
  }
}
