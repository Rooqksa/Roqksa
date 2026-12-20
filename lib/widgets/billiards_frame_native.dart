import 'package:flutter/widgets.dart';

class BilliardsFrame extends StatelessWidget {
  const BilliardsFrame({super.key, required this.game, required this.fallback});

  final Uri game;
  final Widget fallback;

  @override
  Widget build(BuildContext context) => fallback;
}
