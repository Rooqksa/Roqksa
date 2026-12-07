// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/coin_store_service.dart';
import '../services/coin_top_up_service.dart';
import '../services/wheel_wallet_service.dart';
import '../widgets/burgundy_theme.dart';

const _service = CoinTopUpService();

class CoinTopUpScreen extends StatefulWidget {
  const CoinTopUpScreen({
    super.key,
    this.uid,
    this.staffReview = false,
    this.canApprove = true,
    this.canReject = true,
  });

  /// A null UID opens the owner review screen.
  final String? uid;
  final bool staffReview;
  final bool canApprove;
  final bool canReject;

  @override
  State<CoinTopUpScreen> createState() => _CoinTopUpScreenState();
}

class _CoinTopUpScreenState extends State<CoinTopUpScreen> {
  late final _orders = switch (widget.uid) {
    final String uid => _service.watchOwnOrders(uid),
    null => _service.watchPendingOrders(),
  };
  late final _instructions = _service.watchInstructions();
  late final _purchaseMode = const CoinPurchaseSettings().watch();
  late final _wallet = FirebaseFirestore.instance.doc('wallets/${widget.uid}').snapshots();
  String? _reviewing;

  @override
  void initState() {
    super.initState();
    if (widget.uid != null) {
      const WheelWalletService().state().then<void>((_) {}, onError: (Object _) {});
    }
  }

  void _report(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editInstructions(String initial) async {
    var draft = initial;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تعليمات الشحن للأعضاء'),
        content: TextFormField(
          initialValue: initial,
          maxLength: 500,
          maxLines: 4,
          onChanged: (value) => draft = value,
          decoration: const InputDecoration(labelText: 'طريقة التواصل أو الدفع اليدوي'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, draft), child: const Text('حفظ')),
        ],
      ),
    );
    if (value == null || !mounted) return;
    try {
      await _service.saveInstructions(value);
    } catch (_) {
      if (mounted) _report('تعذّر حفظ التعليمات.');
    }
  }

  Future<void> _review(CoinTopUpOrder order, bool approve) async {
    if (_reviewing != null || (approve ? !widget.canApprove : !widget.canReject)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'تأكيد استلام الدفع' : 'رفض طلب الشحن'),
        content: Text(approve
            ? 'هل تحقّقت من استلام الدفع لهذا الطلب؟ ستُضاف ${order.coins} كونز إلى محفظة العضو.'
            : 'سيظهر للعضو أن هذا الطلب رُفض.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _reviewing = order.id);
    try {
      await _service.decide(order.id, approve: approve);
      if (mounted) _report(approve ? 'تم اعتماد الشحن.' : 'تم رفض الطلب.');
    } catch (_) {
      if (mounted) _report('تعذّر تحديث الطلب. ربما سبق مراجعته.');
    } finally {
      if (mounted) setState(() => _reviewing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = widget.uid == null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: BurgundyTheme.of(context),
        child: Scaffold(
          appBar: AppBar(title: Text(owner ? 'طلبات شحن الكونزات' : 'محفظتي')),
          body: StreamBuilder<List<CoinTopUpOrder>>(
            stream: _orders,
            builder: (context, snapshot) {
              final orders = snapshot.data ?? const <CoinTopUpOrder>[];
              final balance = orders.fold<int>(
                0, (sum, order) => sum + (order.status == 'approved' ? order.coins : 0),
              );
              return ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (owner && !widget.staffReview)
                    StreamBuilder<String>(
                      stream: _instructions,
                      builder: (context, snapshot) => OutlinedButton.icon(
                        onPressed: !snapshot.hasData
                            ? null
                            : () => _editInstructions(snapshot.data!),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('تعليمات الشحن للأعضاء'),
                      ),
                    )
                  else if (!owner && snapshot.hasData)
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: _wallet,
                      builder: (context, wallet) {
                        final delta = wallet.data?.data()?['spaceCoinDelta'] as int? ?? 0;
                        return ListTile(
                          leading: const Icon(Icons.account_balance_wallet_outlined),
                          title: Text('الرصيد: ${balance + delta} كونز'),
                          subtitle: const Text('يشمل رصيد الشحن والهدايا وتسويات العجلة'),
                        );
                      },
                    ),
                  if (snapshot.hasError)
                    const ListTile(title: Text('تعذّر تحميل الطلبات.'))
                  else if (!snapshot.hasData)
                    const Center(child: CircularProgressIndicator())
                  else if (orders.isEmpty)
                    ListTile(title: Text(owner ? 'لا توجد طلبات معلّقة.' : 'لا توجد طلبات شحن.')),
                  for (final order in orders)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(order.isGift ? '${order.coins} كونز · هدية من المالك'
                                : order.isFree ? '${order.coins} كونز · مجاني'
                                : '${order.coins} كونز · ${(order.priceHalalas / 100).toStringAsFixed(2)} ر.س'),
                            SelectableText('رقم الطلب: ${order.id}'),
                            if (owner) SelectableText('معرّف الحساب: ${order.uid}'),
                            if (order.reference.isNotEmpty)
                              SelectableText('مرجع التحويل: ${order.reference}'),
                            Text(switch (order.status) {
                              'approved' => 'تم الشحن',
                              'rejected' => 'مرفوض',
                              _ => 'بانتظار المراجعة',
                            }),
                            if (owner)
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (widget.canApprove) StreamBuilder<CoinPurchaseMode>(
                                    stream: _purchaseMode,
                                    builder: (context, mode) => FilledButton(
                                      onPressed: _reviewing == null && mode.data == CoinPurchaseMode.paid
                                          ? () => _review(order, true) : null,
                                      child: Text(mode.data == CoinPurchaseMode.free
                                          ? 'بانتظار تفعيل الشحن المدفوع' : 'اعتماد الشحن'),
                                    ),
                                  ),
                                  if (widget.canReject) TextButton(
                                    onPressed: _reviewing == null ? () => _review(order, false) : null,
                                    child: const Text('رفض'),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
