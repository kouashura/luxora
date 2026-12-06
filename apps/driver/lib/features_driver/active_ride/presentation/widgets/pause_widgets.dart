import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../design_system/foundations/colors/luxora_colors.dart';
import '../../../../../design_system/foundations/typography/luxora_text_styles.dart';
import '../../domain/pause_rules.dart';

typedef PauseState = ({DateTime? pausedAt, int seconds});

final ridePauseProvider =
    StreamProvider.autoDispose.family<PauseState, String>((ref, bookingId) {
  return FirebaseFirestore.instance
      .collection('bookings')
      .doc(bookingId)
      .snapshots()
      .map((s) {
    final d = s.data() ?? {};
    return (
      pausedAt: (d['pausedAt'] as Timestamp?)?.toDate(),
      seconds: (d['pauseSeconds'] as num?)?.toInt() ?? 0,
    );
  });
});

Future<void> pauseRide(String bookingId) {
  return FirebaseFirestore.instance
      .collection('bookings')
      .doc(bookingId)
      .update({'pausedAt': Timestamp.now()});
}

Future<void> resumeRide(String bookingId) async {
  final ref = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
  final snap = await ref.get();
  final at = (snap.data()?['pausedAt'] as Timestamp?)?.toDate();
  if (at == null) return;
  final secs = DateTime.now().difference(at).inSeconds;
  await ref.update({
    'pauseSeconds': FieldValue.increment(secs < 0 ? 0 : secs),
    'pausedAt': FieldValue.delete(),
  });
}

class PauseButton extends ConsumerWidget {
  const PauseButton({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paused =
        ref.watch(ridePauseProvider(bookingId)).valueOrNull?.pausedAt != null;
    return FloatingActionButton.small(
      heroTag: null,
      tooltip: paused ? 'Reprendre' : 'Pause',
      backgroundColor: paused ? LuxoraColors.champagne : LuxoraColors.obsidian,
      foregroundColor: paused ? LuxoraColors.obsidian : LuxoraColors.champagne,
      shape: const CircleBorder(
        side: BorderSide(color: LuxoraColors.champagne),
      ),
      onPressed: () => paused ? resumeRide(bookingId) : pauseRide(bookingId),
      child: Icon(paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
    );
  }
}

class PauseBanner extends ConsumerStatefulWidget {
  const PauseBanner({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<PauseBanner> createState() => _PauseBannerState();
}

class _PauseBannerState extends ConsumerState<PauseBanner> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(ridePauseProvider(widget.bookingId)).valueOrNull;
    final since = st?.pausedAt;
    if (st == null || since == null) return const SizedBox.shrink();

    var live = DateTime.now().difference(since).inSeconds;
    if (live < 0) live = 0;
    final total = st.seconds + live;
    final mm = (total ~/ 60).toString().padLeft(2, '0');
    final ss = (total % 60).toString().padLeft(2, '0');
    final cost = pauseCostFor(total);
    final freeLeft = kFreePauseMinutes - total ~/ 60;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: LuxoraColors.obsidian.withOpacity(0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: LuxoraColors.champagne.withOpacity(0.6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.pause_circle_filled_rounded,
              color: LuxoraColors.champagne),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Course en pause',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.labelLarge.copyWith(fontSize: 14),
                ),
                Text(
                  cost > 0
                      ? 'Supplément : ${cost.toStringAsFixed(0)} F'
                      : 'Gratuit : encore $freeLeft min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LuxoraTextStyles.bodySmall.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Text(
            '$mm:$ss',
            style: LuxoraTextStyles.labelLarge
                .copyWith(fontSize: 20, color: LuxoraColors.champagne),
          ),
        ],
      ),
    );
  }
}
