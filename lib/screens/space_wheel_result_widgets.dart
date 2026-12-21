part of 'space_wheel_screen.dart';

const _wheelSymbols = ['🐤', '🍓', '🐄', '🍉', '🐟', '🍌', '🦐', '🍅'];

String _wheelNumber(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ',',
);

String _wheelCompact(int value) {
  final (divisor, unit) = switch (value) {
    >= 1000000000 => (1000000000, 'B'),
    >= 1000000 => (1000000, 'M'),
    >= 1000 => (1000, 'K'),
    _ => (1, ''),
  };
  if (divisor == 1) return '$value';
  final precision = divisor == 1000 ? 3 : 2;
  final number = (value / divisor)
      .toStringAsFixed(precision)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return '$number $unit';
}

class _RoundReport {
  const _RoundReport(
    this.winner, {
    this.name,
    this.bet,
    this.won,
    this.leaders,
    this.unavailable = false,
  });

  final int winner;
  final String? name;
  final int? bet;
  final int? won;
  final List<({String name, String photo, int won})>? leaders;
  final bool unavailable;
}

class _PrizeChests extends StatelessWidget {
  const _PrizeChests();

  static const _prizes = [
    ('1.2M', Color(0xFFCA9E62), Color(0xFF8C522C)),
    ('1.8M', Color(0xFF6BBDB2), Color(0xFF296765)),
    ('6M', Color(0xFFF9CA62), Color(0xFFAC6531)),
    ('18M', Color(0xFFAE81E1), Color(0xFF6C429E)),
    ('36M', Color(0xFF9CBFFF), Color(0xFF5363AB)),
  ];

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 8),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
    decoration: BoxDecoration(
      color: const Color(0xFF291045),
      border: Border.all(color: const Color(0xFF603389)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        for (final (amount, top, base) in _prizes)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  width: 42,
                  height: 33,
                  child: CustomPaint(painter: _ChestPainter(top, base)),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: const TextStyle(
                      color: Color(0xFFFFEBC1),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _ChestPainter extends CustomPainter {
  const _ChestPainter(this.top, this.base);

  final Color top;
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 42, size.height / 33);
    final paint = Paint();
    void draw(Rect rect, double radius, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius)),
        paint..color = color,
      );
    }

    const trim = Color(0xFFFFD783);
    draw(const Rect.fromLTWH(3, 5, 36, 26), 6, trim);
    draw(const Rect.fromLTWH(5, 7, 32, 22), 4, base);
    draw(const Rect.fromLTWH(5, 7, 32, 10), 4, top);
    draw(const Rect.fromLTWH(9, 5, 3, 26), 1, trim);
    draw(const Rect.fromLTWH(30, 5, 3, 26), 1, trim);
    draw(const Rect.fromLTWH(3, 16, 36, 2), 1, trim);
    draw(const Rect.fromLTWH(17, 13, 8, 10), 2, trim);
    draw(const Rect.fromLTWH(20, 16, 2, 4), 1, base);
  }

  @override
  bool shouldRepaint(covariant _ChestPainter oldDelegate) =>
      oldDelegate.top != top || oldDelegate.base != base;
}

class _WheelHistory extends StatelessWidget {
  const _WheelHistory({required this.results, required this.nameOf});

  final List<int> results;
  final String Function(int) nameOf;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFF30134A),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Text(
          'النتائج',
          style: TextStyle(
            color: Color(0xFFFFD75D),
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 38,
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              transitionBuilder: (child, animation) => ClipRect(
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(.12, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
              ),
              child: results.isEmpty
                  ? const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        'تظهر بعد أول جولة',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  : ListView.separated(
                      key: ValueKey(results.join(',')),
                      scrollDirection: Axis.horizontal,
                      itemCount: results.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 5),
                      itemBuilder: (context, index) {
                        final result = results[index];
                        return Semantics(
                          label: nameOf(result),
                          child: Container(
                            alignment: Alignment.center,
                            width: 38,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFFFAEAD1),
                              border: Border.all(
                                color: index == 0
                                    ? const Color(0xFFF4C660)
                                    : const Color(0xFF805B9A),
                                width: 2,
                              ),
                            ),
                            child: Text(
                              _wheelSymbols[result],
                              key: ValueKey('space-wheel-history-$index'),
                              style: const TextStyle(fontSize: 19),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _WheelResultPanel extends StatelessWidget {
  const _WheelResultPanel({
    super.key,
    required this.round,
    required this.report,
    required this.winnerName,
    required this.practice,
    required this.onClose,
    required this.visibleFor,
  });

  final int round;
  final _RoundReport report;
  final String winnerName;
  final bool practice;
  final VoidCallback onClose;
  final Duration visibleFor;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 520,
        maxHeight: MediaQuery.sizeOf(context).height * .62,
      ),
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 14),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xF23079C8), Color(0xF1444CAD), Color(0xF4542898)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border(top: BorderSide(color: Color(0xFFBCCCF7), width: 2)),
            borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
            boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 24)],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'نتيجة الجولة ${_wheelNumber(round)}',
                      style: const TextStyle(
                        color: Color(0xFFFFE9BC),
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const Spacer(),
                    if (report.leaders != null || report.unavailable)
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: visibleFor.inMilliseconds.toDouble(),
                          end: 0,
                        ),
                        duration: visibleFor,
                        builder: (context, milliseconds, child) => Text(
                          '${(milliseconds / 1000).ceil()}s',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            color: Color(0xFFE3ECFF),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    IconButton(
                      color: Colors.white,
                      tooltip: 'إغلاق النتيجة',
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _wheelSymbols[report.winner],
                      style: const TextStyle(fontSize: 31),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      winnerName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 66,
                      height: 66,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x55362B91),
                        border: Border.all(color: const Color(0x99FFDA82)),
                      ),
                      child: const Icon(
                        Icons.emoji_events_rounded,
                        color: Color(0xFFFFDA82),
                        size: 34,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        children: [
                          if (report.name case final name?)
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white),
                            ),
                          _amount('رهانك', report.bet),
                          const SizedBox(height: 5),
                          _amount('فوزك', report.won),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'أفضل 3 فائزين',
                  style: TextStyle(
                    color: Color(0xFFFFD75D),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                if (practice ||
                    report.leaders == null ||
                    report.leaders!.isEmpty)
                  Text(
                    practice
                        ? 'جولة تدريبية'
                        : report.unavailable
                        ? 'تعذّر تحميل ترتيب الجولة'
                        : report.leaders == null
                        ? 'جارٍ تحميل نتيجة الجولة…'
                        : 'لا يوجد فائزون في هذه الجولة',
                    style: const TextStyle(color: Colors.white70),
                  )
                else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final index in [2, 0, 1])
                        Expanded(
                          child: index < report.leaders!.length
                              ? _leader(index, report.leaders![index])
                              : const SizedBox.shrink(),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _amount(String title, int? value) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(color: Color(0xFFE3ECFF), fontSize: 15),
      ),
      const Spacer(),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value == null ? '—' : _wheelCompact(value),
            textDirection: TextDirection.ltr,
            semanticsLabel: value == null ? null : _wheelNumber(value),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _leader(int index, ({String name, String photo, int won}) leader) {
    const medals = [Color(0xFFFFD36C), Color(0xFFE3DBF2), Color(0xFFE39D74)];
    final medal = medals[index];
    final initial = String.fromCharCode(leader.name.runes.first);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Icon(Icons.workspace_premium, size: 18, color: medal),
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: medal, width: 2),
            ),
            child: ClipOval(
              child: SizedBox.square(
                dimension: index == 0 ? 55 : 43,
                child: ColoredBox(
                  color: const Color(0xFF39205B),
                  child: leader.photo.isEmpty
                      ? Center(
                          child: Text(initial, style: TextStyle(color: medal)),
                        )
                      : Image.network(
                          leader.photo,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Center(
                            child: Text(
                              initial,
                              style: TextStyle(color: medal),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: medal,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              '‎${index + 1} · ${leader.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF24193D),
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              _wheelCompact(leader.won),
              textDirection: TextDirection.ltr,
              semanticsLabel: _wheelNumber(leader.won),
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
