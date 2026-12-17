import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import 'castle_bag_service.dart';

abstract final class CastleRank {
  static const finalLevel = 35;
  static const _tiers = ['جنرال', 'سلطات', 'هيبة ١', 'هيبة ٢', 'ملك'];

  static String label(int level) =>
      level <= 30 ? 'المستوى $level' : _tiers[math.min(level, finalLevel) - 31];
}

enum CityBuilding {
  hall('قاعة المدينة'),
  barracks('الثكنة'),
  warehouse('المخزون'),
  farm('المزرعة'),
  lumberyard('منشرة الخشب'),
  quarry('محجر الحجر'),
  stable('الإسطبل'),
  workshop('ورشة الحرب'),
  academy('الأكاديمية', expansion: true),
  market('السوق', expansion: true),
  watchtower('برج المراقبة', expansion: true),
  archeryRange('ميدان الرماية', expansion: true),
  eliteAcademy('أكاديمية النخبة', expansion: true, minimumHall: 20),
  hospital('المستشفى', expansion: true, reservedPlot: 6),
  ironMine('مناجم الحديد', expansion: true, reservedPlot: 7),
  wall('سور القلعة', expansion: true, reservedPlot: 8);

  const CityBuilding(
    this.label, {
    this.expansion = false,
    this.minimumHall = 1,
    this.reservedPlot,
  });

  final String label;
  final bool expansion;
  final int minimumHall;
  final int? reservedPlot;

  String get artwork {
    final model = switch (this) {
      archeryRange => 'barracks',
      eliteAcademy => 'academy',
      _ => name,
    };
    return 'assets/tribes/royal-$model.webp';
  }

  Duration upgradeDuration(int level) =>
      Duration(seconds: 30 * math.max(1, level));

  CityStock upgradeCost(int level) {
    final tier = math.max(1, level);
    return CityStock(food: 90 * tier, wood: 70 * tier, stone: 50 * tier);
  }
}

enum ArmyUnit {
  infantry(
    'حملة الدروع والسيوف',
    CityBuilding.barracks,
    1,
    CityStock(food: 20, wood: 5, stone: 0),
  ),
  archers(
    'رماة السهام',
    CityBuilding.archeryRange,
    1,
    CityStock(food: 20, wood: 12, stone: 0),
  ),
  cavalry(
    'فرسان خفيفون',
    CityBuilding.stable,
    2,
    CityStock(food: 32, wood: 12, stone: 0),
  ),
  catapults(
    'مجانيق',
    CityBuilding.workshop,
    2,
    CityStock(food: 18, wood: 24, stone: 14),
  ),
  spearmen(
    'حملة الرماح',
    CityBuilding.barracks,
    2,
    CityStock(food: 25, wood: 10, stone: 0),
  ),
  heavyCavalry(
    'فرسان ثقيلون',
    CityBuilding.stable,
    4,
    CityStock(food: 48, wood: 18, stone: 10),
  ),
  crossbowmen(
    'رماة النشاب',
    CityBuilding.archeryRange,
    3,
    CityStock(food: 28, wood: 22, stone: 0),
  ),
  rams(
    'مدقات الأسوار',
    CityBuilding.workshop,
    4,
    CityStock(food: 28, wood: 38, stone: 22),
  ),
  armoredGuard(
    'المشاة المدرّعون · جيش ١١',
    CityBuilding.eliteAcademy,
    1,
    CityStock(food: 70, wood: 30, stone: 20),
  ),
  warElephants(
    'الفيلة المدرّعة · جيش ١٢',
    CityBuilding.eliteAcademy,
    2,
    CityStock(food: 90, wood: 50, stone: 32),
  ),
  eliteArchers(
    'نشّابو النخبة · جيش ١٣',
    CityBuilding.eliteAcademy,
    3,
    CityStock(food: 100, wood: 68, stone: 30),
  ),
  royalGuard(
    'الحرس الملكي',
    CityBuilding.eliteAcademy,
    4,
    CityStock(food: 120, wood: 74, stone: 48),
  );

  const ArmyUnit(this.label, this.building, this.requiredLevel, this.cost);

  final String label;
  final CityBuilding building;
  final int requiredLevel;
  final CityStock cost;

  ArmyUnit get formationType => switch (this) {
    spearmen || armoredGuard || royalGuard => infantry,
    heavyCavalry || warElephants => cavalry,
    crossbowmen || eliteArchers => archers,
    rams => catapults,
    _ => this,
  };

  String get role => switch (this) {
    infantry || armoredGuard || royalGuard => 'يحمي الصفوف الخلفية',
    spearmen => 'يتصدى للفرسان',
    cavalry => 'يُسرع المسيرة ويضغط على الرماة',
    heavyCavalry || warElephants => 'هجوم قوي على الصف الخلفي',
    archers => 'سهام سريعة من بعيد',
    crossbowmen || eliteArchers => 'ضرر أعلى من مسافة بعيدة',
    catapults || rams => 'يضعف دفاع الأسوار ويزيد قدرة حمل الغنائم',
  };

  CityStock trainingCost(int quantity) => CityStock(
    food: (cost.food * quantity + 9) ~/ 10,
    wood: (cost.wood * quantity + 9) ~/ 10,
    stone: (cost.stone * quantity + 9) ~/ 10,
  );
}

class CityStock {
  const CityStock({
    required this.food,
    required this.wood,
    required this.stone,
  });

  factory CityStock.fromData(Map<String, dynamic> data) => CityStock(
    food: data['food'] as int,
    wood: data['wood'] as int,
    stone: data['stone'] as int,
  );

  final int food;
  final int wood;
  final int stone;

  bool covers(CityStock cost) =>
      food >= cost.food && wood >= cost.wood && stone >= cost.stone;

  Map<String, int> toData() => {'food': food, 'wood': wood, 'stone': stone};

  CityStock spend(CityStock cost) => CityStock(
    food: food - cost.food,
    wood: wood - cost.wood,
    stone: stone - cost.stone,
  );
}

enum CityTrade {
  food(
    'حزمة غذاء',
    '٤٠ غذاء مقابل ٥٠ خشب',
    CityStock(food: 40, wood: -50, stone: 0),
  ),
  wood(
    'حزمة خشب',
    '٤٠ خشب مقابل ٥٠ حجر',
    CityStock(food: 0, wood: 40, stone: -50),
  ),
  stone(
    'حزمة حجر',
    '٤٠ حجر مقابل ٥٠ غذاء',
    CityStock(food: -50, wood: 0, stone: 40),
  );

  const CityTrade(this.label, this.description, this.change);

  final String label;
  final String description;
  final CityStock change;
}

class CityUpgrade {
  CityUpgrade.fromData(Map data)
    : building = CityBuilding.values.byName(data['building'] as String),
      fromLevel = data['fromLevel'] as int,
      plot = data['plot'] as int?,
      startedAt = (data['startedAt'] as Timestamp?)?.toDate();

  final CityBuilding building;
  final int fromLevel;
  final int? plot;
  final DateTime? startedAt;

  int get nextLevel => fromLevel + 1;

  Duration remaining(DateTime now) {
    final duration = building.upgradeDuration(fromLevel);
    final start = startedAt;
    if (start == null) return duration;
    final wait = start.add(duration).difference(now);
    return wait.isNegative ? Duration.zero : wait;
  }
}

class TribeCity {
  TribeCity.fromData(Map<String, dynamic> data)
    : levels = Map<String, int>.from(data['levels'] as Map),
      units = Map<String, int>.from(data['units'] as Map),
      stock = CityStock.fromData(
        Map<String, dynamic>.from(data['stock'] as Map),
      ),
      lastHarvestAt = (data['lastHarvestAt'] as Timestamp?)?.toDate(),
      plots = Map<String, int>.from(data['plots'] as Map? ?? const {}),
      upgrade = switch (data['expansion'] ?? data['upgrade']) {
        final Map job => CityUpgrade.fromData(job),
        _ => null,
      };

  static const maxTrainingBatch = 50000;
  static const harvestInterval = Duration(minutes: 1);

  static const plotCount = 6;

  final Map<String, int> levels;
  final Map<String, int> plots;
  final Map<String, int> units;
  final CityStock stock;
  final DateTime? lastHarvestAt;
  final CityUpgrade? upgrade;

  int level(CityBuilding building) => levels[building.name] ?? 0;

  CityBuilding? buildingAt(int plot) {
    for (final building in CityBuilding.values) {
      if (plots[building.name] == plot) return building;
    }
    return null;
  }

  int? constructionPlot(CityBuilding building) {
    if (!building.expansion || level(building) != 0) return null;
    if (building.reservedPlot case final plot?) return plot;
    for (var plot = 0; plot < plotCount; plot++) {
      if (buildingAt(plot) == null) return plot;
    }
    return null;
  }

  int unitCount(ArmyUnit unit) => units[unit.name] ?? 0;
  int get totalUnits => units.values.fold(0, (sum, count) => sum + count);
  int get storageCapacity => level(CityBuilding.warehouse) * 750;

  Duration harvestWait(DateTime now) {
    final last = lastHarvestAt;
    if (last == null) return harvestInterval;
    final left = last.add(harvestInterval).difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  CityStock get harvest => CityStock(
    food: math.min(storageCapacity, stock.food + 65 * level(CityBuilding.farm)),
    wood: math.min(
      storageCapacity,
      stock.wood + 55 * level(CityBuilding.lumberyard),
    ),
    stone: math.min(
      storageCapacity,
      stock.stone + 45 * level(CityBuilding.quarry),
    ),
  );

  bool canUpgrade(CityBuilding building, {int? plot}) {
    final current = level(building);
    return upgrade == null &&
        (building != CityBuilding.hall || current < CastleRank.finalLevel) &&
        level(CityBuilding.hall) >= building.minimumHall &&
        (building == CityBuilding.hall || current < level(CityBuilding.hall)) &&
        (current > 0 ||
            (building.expansion &&
                plot != null &&
                plot >= 0 &&
                (building.reservedPlot == null
                    ? plot < plotCount
                    : plot == building.reservedPlot) &&
                buildingAt(plot) == null)) &&
        stock.covers(building.upgradeCost(current));
  }

  CityStock tradeResult(CityTrade offer) => CityStock(
    food: stock.food + offer.change.food,
    wood: stock.wood + offer.change.wood,
    stone: stock.stone + offer.change.stone,
  );

  bool canTrade(CityTrade offer) {
    final next = tradeResult(offer);
    return [
      next.food,
      next.wood,
      next.stone,
    ].every((value) => value >= 0 && value <= storageCapacity);
  }

  int maxTraining(ArmyUnit unit) {
    if (level(unit.building) < unit.requiredLevel ||
        level(CityBuilding.hall) < unit.building.minimumHall)
      return 0;
    var available = stock.food * 10 ~/ unit.cost.food;
    if (unit.cost.wood > 0) {
      available = math.min(available, stock.wood * 10 ~/ unit.cost.wood);
    }
    if (unit.cost.stone > 0) {
      available = math.min(available, stock.stone * 10 ~/ unit.cost.stone);
    }
    return math.min(available, maxTrainingBatch);
  }
}

class TribeCityService {
  const TribeCityService({this.secondary = false});

  final bool secondary;

  DocumentReference<Map<String, dynamic>> _city(String id) => FirebaseFirestore
      .instance
      .doc('tribes/$id/game/${secondary ? 'secondCity' : 'city'}');

  Stream<TribeCity?> watch(String id) => _city(id).snapshots().map((snapshot) {
    final data = snapshot.data();
    return data == null ? null : TribeCity.fromData(data);
  });

  Future<void> found(String id) async {
    final ref = _city(id);
    await ref.firestore.runTransaction<void>((transaction) async {
      if ((await transaction.get(ref)).exists) return;
      final marker = ref.firestore.doc('worldCastles/$id');
      var publishSecond = false;
      if (secondary) {
        final primary = await transaction.get(
          const TribeCityService()._city(id),
        );
        final hall = (primary.data()?['levels'] as Map?)?['hall'] as int? ?? 0;
        if (hall < CastleRank.finalLevel) {
          throw StateError(
            'تفتح القلعة الثانية عند وصول القلعة الأولى إلى ملك.',
          );
        }
        publishSecond = (await transaction.get(marker)).exists;
      }
      transaction.set(ref, {
        'levels': {
          for (final building in CityBuilding.values)
            if (!building.expansion) building.name: 1,
        },
        'units': {for (final unit in ArmyUnit.values.take(4)) unit.name: 0},
        'stock': const CityStock(food: 300, wood: 300, stone: 300).toData(),
        'lastHarvestAt': FieldValue.serverTimestamp(),
        'action': 'found',
        'target': '',
      });
      if (publishSecond) transaction.update(marker, {'secondHallLevel': 1});
    });
  }

  Future<void> harvest(String id) => CastleBagService(id, secondary).harvest();

  Future<void> upgrade(
    String id,
    CityBuilding building, {
    required int fromLevel,
    int? plot,
  }) => _change(id, (city) {
    if (city.level(building) != fromLevel ||
        !city.canUpgrade(building, plot: plot)) {
      throw StateError('شروط البناء أو الترقية غير مكتملة.');
    }
    return {
      (building.expansion ? 'expansion' : 'upgrade'): {
        'building': building.name,
        'fromLevel': fromLevel,
        'startedAt': FieldValue.serverTimestamp(),
        if (building.expansion)
          'plot': fromLevel == 0 ? plot : city.plots[building.name],
      },
      'stock': city.stock.spend(building.upgradeCost(fromLevel)).toData(),
      'action': building.expansion ? 'expansionStart' : 'upgradeStart',
      'target': building.name,
    };
  });

  Future<void> finishUpgrade(String id) async {
    final ref = _city(id);
    final marker = ref.firestore.doc('worldCastles/$id');
    await ref.firestore.runTransaction<void>((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) return;
      final city = TribeCity.fromData(data);
      final job = city.upgrade;
      if (job == null || job.remaining(DateTime.now()) != Duration.zero) return;
      final publish =
          job.building == CityBuilding.hall &&
          (await transaction.get(marker)).exists;
      transaction.update(ref, {
        'levels': {...city.levels, job.building.name: job.nextLevel},
        (job.building.expansion ? 'expansion' : 'upgrade'): FieldValue.delete(),
        if (job.fromLevel == 0)
          'plots': {...city.plots, job.building.name: job.plot},
        'action': job.building.expansion ? 'expansionFinish' : 'upgradeFinish',
        'target': job.building.name,
      });
      if (publish) {
        transaction.update(marker, {
          (secondary ? 'secondHallLevel' : 'hallLevel'): job.nextLevel,
        });
      }
    });
  }

  Future<void> trade(String id, CityTrade offer) => _change(id, (city) {
    if (!city.canTrade(offer)) {
      throw StateError('الموارد غير كافية أو سعة المخزون لا تسمح بالتبادل.');
    }
    return {
      'stock': city.tradeResult(offer).toData(),
      'action': 'trade',
      'target': offer.name,
    };
  });

  Future<void> train(String id, ArmyUnit unit, int quantity) =>
      _change(id, (city) {
        if (quantity <= 0 || quantity > city.maxTraining(unit)) {
          throw StateError('الموارد الحالية لا تكفي لتدريب هذا العدد.');
        }
        return {
          'units': {...city.units, unit.name: city.unitCount(unit) + quantity},
          'stock': city.stock.spend(unit.trainingCost(quantity)).toData(),
          'action': 'train',
          'target': unit.name,
        };
      });

  Future<void> _change(
    String id,
    Map<String, Object> Function(TribeCity) change,
  ) async {
    final ref = _city(id);
    await ref.firestore.runTransaction<void>((transaction) async {
      final data = (await transaction.get(ref)).data();
      if (data == null) throw StateError('أسّس المدينة أولاً.');
      transaction.update(ref, change(TribeCity.fromData(data)));
    });
  }
}
