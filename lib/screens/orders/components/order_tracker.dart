import 'package:flexiphones/extensions/value_formating.dart';
import 'package:flexiphones/models/order_m.dart';
import 'package:flexiphones/models/review_m.dart';
import 'package:flexiphones/provider/provider_class.dart';
import 'package:flexiphones/screens/reviews/reviews.dart';
import 'package:flexiphones/shared_widgets/generalwidgets.dart';
import 'package:flexiphones/shared_widgets/neu.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

const _blue = Color(0xFF0071E3);
const _green = Color(0xFF30A14E);
const _red = Color(0xFFE5484D);

// ===========================================================================
// Order tracker — drawn straight from receipt.steps (server-decided).
// ===========================================================================

/// A clean vertical timeline of the order's progress. Steps come exactly as
/// the server sends them; the app does not work the order out itself.
class OrderTracker extends StatelessWidget {
  const OrderTracker({super.key, required this.steps});
  final List<ReceiptStep> steps;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    if (steps.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 4, 10, 4),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: Neu.card(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ch.onSurface.withOpacity(0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_shipping_rounded, size: 18, color: _blue),
              const SizedBox(width: 8),
              Text(
                "Order progress",
                style: ptstyle(size: 13, weight: 700, color: ch.onSurface),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < steps.length; i++)
            _StepRow(
              step: steps[i],
              isLast: i == steps.length - 1,
              index: i,
            ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.isLast,
    required this.index,
  });

  final ReceiptStep step;
  final bool isLast;
  final int index;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final done = step.isDone;
    final current = step.isCurrent;
    final reached = done || current;
    final dotColor = done ? _green : (current ? _blue : ch.onSurface.withOpacity(0.18));

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left rail: the dot and the connector down to the next step.
          Column(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: Duration(milliseconds: 260 + index * 60),
                curve: Curves.easeOutBack,
                builder: (_, s, child) => Transform.scale(scale: s, child: child),
                child: _Dot(done: done, current: current, color: dotColor),
              ),
              if (!isLast)
                Expanded(
                  child: _Connector(filled: done),
                ),
            ],
          ),
          const SizedBox(width: 14),
          // Label + state word. Expanded + soft-wrap so a long server label
          // can never overflow (no black/yellow stripe).
          Expanded(
            child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 6 : 18, top: 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.label,
                  softWrap: true,
                  style: ptstyle(
                    size: 13.5,
                    weight: reached ? 700 : 500,
                    color: reached ? ch.onSurface : ch.onSurfaceVariant,
                  ),
                ),
                if (current) ...[
                  const SizedBox(height: 2),
                  Text(
                    "In progress",
                    style: ptstyle(size: 11, weight: 600, color: _blue),
                  ),
                ],
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.current, required this.color});
  final bool done;
  final bool current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    if (done) {
      return Container(
        width: 24,
        height: 24,
        decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
      );
    }
    if (current) {
      // A soft pulsing ring to draw the eye to where things stand now.
      return SizedBox(
        width: 24,
        height: 24,
        child: Stack(
          alignment: Alignment.center,
          children: [
            _Pulse(),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _blue,
                shape: BoxShape.circle,
                border: Border.all(color: ch.surface, width: 3),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: Colors.transparent,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
    );
  }
}

/// A gentle repeating halo behind the current step's dot.
class _Pulse extends StatefulWidget {
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final t = _c.value;
        return Container(
          width: 24 + 16 * t,
          height: 24 + 16 * t,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _blue.withOpacity((1 - t) * 0.25),
          ),
        );
      },
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.filled});
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return Container(
      width: 3,
      margin: const EdgeInsets.symmetric(vertical: 2),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: filled ? 1 : 0),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
        builder: (_, v, _) => Column(
          children: [
            Expanded(
              flex: (v * 100).round().clamp(0, 100),
              child: Container(color: _green),
            ),
            Expanded(
              flex: (100 - v * 100).round().clamp(0, 100),
              child: Container(color: ch.onSurface.withOpacity(0.10)),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// "I have received my phone" — highlighted card + confirmation sheet.
// ===========================================================================

/// The highlighted card above the tracker. Shown only when
/// receipt.canConfirm is true. The button opens a sheet; it never confirms
/// by itself.
class ReceiptConfirmCard extends StatelessWidget {
  const ReceiptConfirmCard({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final receipt = order.receipt;
    if (receipt == null) return const SizedBox.shrink();

    // Already received: a calm confirmation chip.
    if (receipt.received) {
      return Container(
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 2),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _green.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _green.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: _green),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                receipt.receivedAt != null
                    ? "You confirmed you received this phone on ${receipt.receivedAt!.formatDateNoTime()}."
                    : "You confirmed you received this phone.",
                style: ptstyle(size: 12.5, weight: 600, color: ch.onSurface),
              ),
            ),
          ],
        ),
      );
    }

    if (!receipt.canConfirm) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 2),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2E8BFF), Color(0xFF0058C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _blue.withOpacity(0.3),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.phone_iphone_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  "Got your phone?",
                  style: ptstyle(size: 16, weight: 800, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            receipt.prompt ??
                "Confirm here, but only once the phone is in your hand.",
            style: ptstyle(
              size: 12.5,
              weight: 400,
              color: Colors.white.withOpacity(0.92),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => showReceiptConfirmSheet(context, order),
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: Text(
                "I have received it",
                style: ptstyle(size: 14, weight: 700),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              onPressed: () => _confirmNotReceived(context, order),
              child: Text(
                "I have not received it",
                style: ptstyle(
                  size: 12.5,
                  weight: 600,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmNotReceived(BuildContext context, Order order) async {
  final ch = Theme.of(context).colorScheme;
  final sure = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        "Haven't received it?",
        style: ptstyle(size: 17, weight: 800, color: ch.onSurface),
      ),
      content: Text(
        "We'll let the FlexiPhones team know so they can look into it. Only do this if you really don't have the phone.",
        style: ptstyle(size: 13, weight: 400, color: ch.onSurfaceVariant),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text("Cancel", style: ptstyle(size: 13, weight: 600)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _red),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text("Yes, report it", style: ptstyle(size: 13, weight: 700)),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;

  final p = Provider.of<SharedProvider>(context, listen: false);
  final res = await p.reportNotReceived(order.id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(behavior: SnackBarBehavior.floating, content: Text(res.message)),
  );
}

/// The full confirmation sheet: the terms, two boxes that must both be
/// ticked, and a button that cannot fire until they are. Confirming cannot
/// be undone.
Future<void> showReceiptConfirmSheet(BuildContext context, Order order) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ReceiptConfirmSheet(order: order),
  );
}

class _ReceiptConfirmSheet extends StatefulWidget {
  const _ReceiptConfirmSheet({required this.order});
  final Order order;

  @override
  State<_ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends State<_ReceiptConfirmSheet> {
  bool _inHand = false;
  bool _agree = false;
  bool _busy = false;
  String? _error;

  bool get _ready => _inHand && _agree && !_busy;

  Future<void> _submit() async {
    final p = Provider.of<SharedProvider>(context, listen: false);
    final receipt = widget.order.receipt;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await p.confirmOrderReceived(
      widget.order.id,
      receipt?.termsVersion,
    );
    if (!mounted) return;
    setState(() => _busy = false);

    if (res.status == 200) {
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(res.message),
        ),
      );
      _offerReview(context, res.review);
      return;
    }
    // 409 terms_changed: the order was refetched; show the new terms.
    setState(() => _error = res.message);
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    // Read the freshest receipt from the provider (terms may have changed).
    final order = context.select<SharedProvider, Order?>(
      (p) => p.orderData?.id == widget.order.id ? p.orderData : widget.order,
    );
    final receipt = order?.receipt ?? widget.order.receipt;
    final terms = receipt?.terms ?? const [];

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scroll) => Container(
        decoration: BoxDecoration(
          color: Neu.bg(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 5,
              decoration: BoxDecoration(
                color: ch.onSurface.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 10),
                children: [
                  Text(
                    "Confirm you received your phone",
                    style: ptstyle(size: 21, weight: 800, color: ch.onSurface)
                        .copyWith(letterSpacing: -0.5),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Please read these before you confirm. This cannot be undone.",
                    style: ptstyle(
                      size: 13,
                      weight: 400,
                      color: ch.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final t in terms)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.check_circle_outline_rounded,
                              size: 18,
                              color: _blue,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              t,
                              style: ptstyle(
                                size: 13,
                                weight: 500,
                                color: ch.onSurface,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  _CheckRow(
                    value: _inHand,
                    label: "The phone is in my hand now",
                    onChanged: (v) => setState(() {
                      _inHand = v;
                      _error = null;
                    }),
                  ),
                  _CheckRow(
                    value: _agree,
                    label: "I have read and agree to the points above",
                    onChanged: (v) => setState(() {
                      _agree = v;
                      _error = null;
                    }),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            size: 16, color: _red),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _error!,
                            style: ptstyle(size: 12, weight: 500, color: _red),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            // The actions sit on a fixed footer so they're always reachable.
            Container(
              padding: EdgeInsets.fromLTRB(
                22,
                10,
                22,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: Neu.card(context),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(22)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _ready ? _green : ch.onSurface.withOpacity(0.12),
                        disabledBackgroundColor: ch.onSurface.withOpacity(0.10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: _ready ? _submit : null,
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              "Yes, I have received it",
                              style: ptstyle(
                                size: 15.5,
                                weight: 700,
                                color: _ready
                                    ? Colors.white
                                    : ch.onSurfaceVariant,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy ? null : () => Navigator.of(context).pop(),
                    child: Text(
                      "Not yet",
                      style: ptstyle(
                        size: 13.5,
                        weight: 600,
                        color: ch.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.value,
    required this.label,
    required this.onChanged,
  });
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onChanged(!value);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: value ? _blue.withOpacity(0.07) : ch.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: value ? _blue.withOpacity(0.5) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: value ? _blue : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: value ? _blue : ch.onSurface.withOpacity(0.3),
                  width: 2,
                ),
              ),
              child: value
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: ptstyle(
                  size: 13,
                  weight: 600,
                  color: ch.onSurface,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// After a successful confirm, offer to rate whichever of the shop / phone
/// can be reviewed. The customer can skip.
Future<void> _offerReview(BuildContext context, Map<String, dynamic>? review) async {
  if (review == null) return;
  final vendor = review['vendor'] is Map ? Map<String, dynamic>.from(review['vendor']) : null;
  final product = review['product'] is Map ? Map<String, dynamic>.from(review['product']) : null;
  final canVendor = vendor != null && vendor['can_review'] == true;
  final canProduct = product != null && product['can_review'] == true;
  if (!canVendor && !canProduct) return;

  await Future.delayed(const Duration(milliseconds: 400));
  if (!context.mounted) return;

  final ch = Theme.of(context).colorScheme;
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => Container(
      decoration: BoxDecoration(
        color: Neu.bg(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        16,
        22,
        16 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 5,
              decoration: BoxDecoration(
                color: ch.onSurface.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Icon(Icons.celebration_rounded, size: 40, color: _green),
          const SizedBox(height: 10),
          Text(
            "Enjoy your phone!",
            textAlign: TextAlign.center,
            style: ptstyle(size: 20, weight: 800, color: ch.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            "Would you tell others how it went?",
            textAlign: TextAlign.center,
            style: ptstyle(size: 13, weight: 400, color: ch.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          if (canProduct)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                height: 50,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, "product"),
                  icon: const Icon(Icons.phone_iphone_rounded, size: 18),
                  label: Text(
                    "Rate ${product['name'] ?? 'the phone'}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ptstyle(size: 14, weight: 700),
                  ),
                ),
              ),
            ),
          if (canVendor)
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: canProduct ? ch.surfaceContainerHighest : _blue,
                  foregroundColor: canProduct ? ch.onSurface : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => Navigator.pop(context, "vendor"),
                icon: const Icon(Icons.storefront_rounded, size: 18),
                label: Text(
                  "Rate ${vendor['name'] ?? 'the shop'}",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ptstyle(size: 14, weight: 700),
                ),
              ),
            ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: Text(
              "Maybe later",
              style: ptstyle(size: 13.5, weight: 600, color: ch.onSurfaceVariant),
            ),
          ),
        ],
      ),
    ),
  );

  if (choice == null || !context.mounted) return;
  if (choice == "product" && canProduct) {
    await showReviewEditor(
      context,
      target: ReviewTarget.product,
      targetId: int.tryParse("${product['id']}") ?? 0,
      targetName: product['name']?.toString() ?? "the phone",
    );
    if (!context.mounted) return;
    // Offer the shop next if it can also be rated.
    if (canVendor) {
      await showReviewEditor(
        context,
        target: ReviewTarget.vendor,
        targetId: int.tryParse("${vendor['id']}") ?? 0,
        targetName: vendor['name']?.toString() ?? "the shop",
      );
    }
  } else if (choice == "vendor" && canVendor) {
    await showReviewEditor(
      context,
      target: ReviewTarget.vendor,
      targetId: int.tryParse("${vendor['id']}") ?? 0,
      targetName: vendor['name']?.toString() ?? "the shop",
    );
  }
}
