enum RoomGame {
  carrom('كيرم'),
  ludo('لودو'),
  jackarooWild('جاكارو مجنونة'),
  jackaroo('جاكارو عادية'),
  candy('كاندي'),
  quiz('من سيربح المليون؟'),
  bubbles('فقاعات'),
  eightBall('بلياردو 8 كرات');

  const RoomGame(this.title);
  final String title;

  bool get race => this == ludo || this == jackaroo || this == jackarooWild;
}

const roomQuizQuestions = [
  ('ما عاصمة المملكة العربية السعودية؟', ['جدة', 'الرياض', 'مكة', 'الدمام'], 1),
  ('كم عدد أيام السنة الكبيسة؟', ['364', '365', '366', '367'], 2),
  ('ما الكوكب الأحمر؟', ['الزهرة', 'المشتري', 'المريخ', 'زحل'], 2),
  ('كم ضلعاً للمثلث؟', ['2', '3', '4', '5'], 1),
  ('ما أكبر محيط في العالم؟', ['الأطلسي', 'الهندي', 'المتجمد', 'الهادئ'], 3),
];

class RoomGameRound {
  RoomGameRound(this.game, String matchId, int players, List<dynamic> actions)
    : scores = List.filled(players, 0) {
    var seed = 0;
    for (final code in matchId.codeUnits) {
      seed = (seed * 131 + code) % 65521;
    }
    for (final action in actions) {
      if (finished) break;
      final inputs = action as Map;
      if (inputs['pass'] != 1) {
        if (game.race) {
          lastRoll = 1 + _number(seed, index);
          scores[turn] += game == RoomGame.jackarooWild && lastRoll == 6
              ? 8
              : lastRoll;
        } else if (game == RoomGame.quiz) {
          if (inputs['answer'] == question.$3) scores[turn]++;
        } else if (inputs['choice'] == _number(seed, index)) {
          scores[turn]++;
        }
      }
      index++;
    }
    target = _number(seed, index);
  }

  final RoomGame game;
  final List<int> scores;
  int index = 0;
  int lastRoll = 0;
  late final int target;

  int get turn => index % scores.length;
  int get goal => game.race ? 30 : 10;
  bool get finished => game == RoomGame.quiz
      ? index >= scores.length * roomQuizQuestions.length
      : index >= 120 || scores.any((score) => score >= goal);

  (String, List<String>, int) get question =>
      roomQuizQuestions[(index ~/ scores.length) % roomQuizQuestions.length];

  static int _number(int seed, int index) =>
      ((seed + 173 * index) * (seed + 71 * index + 1) % 65521) % 6;
}
