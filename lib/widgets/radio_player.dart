import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/radio_station.dart';
import '../state/radio_controller.dart';
import '../theme/app_tokens.dart';
import 'clean_toast.dart';
import 'radio_artwork.dart';

/// Compact live-radio bar shown above the bottom navigation when a station is
/// tuned in, mirroring the local MiniPlayer's geometry.
class RadioMiniPlayer extends StatelessWidget {
  const RadioMiniPlayer({super.key, this.onOpen});

  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radio = context.watch<RadioController>();
    final station = radio.currentStation;
    if (station == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Material(
        color: p.surface,
        borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
        child: InkWell(
          onTap: onOpen ?? () => RadioNowPlayingSheet.open(context),
          borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
              border: Border.all(
                color: p.brandAccent.withValues(alpha: 0.42),
                width: 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
              child: Row(
                children: [
                  RadioArtwork(station: station, size: 42),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: p.accentSoft,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  LiveEqualizer(
                                    width: 9,
                                    height: 7,
                                    animate: radio.isPlaying,
                                    color: p.brandAccent,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'LIVE',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.8,
                                      color: p.brandAccent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          station.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: radio.isPlaying ? 'Pause' : 'Play',
                    onPressed: radio.togglePlayPause,
                    icon: radio.isBuffering
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.brandAccent,
                            ),
                          )
                        : Icon(
                            radio.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: p.textPrimary,
                            size: 24,
                          ),
                  ),
                  IconButton(
                    tooltip: 'Close radio',
                    onPressed: radio.stop,
                    icon: Icon(Icons.close_rounded, color: p.iconIdle, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen live radio player sheet.
class RadioNowPlayingSheet extends StatelessWidget {
  const RadioNowPlayingSheet({super.key});

  static Future<void> open(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RadioNowPlayingSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radio = context.watch<RadioController>();
    final station = radio.currentStation;
    if (station == null) return const SizedBox.shrink();

    final favorite = radio.isFavorite(station);
    final height = MediaQuery.sizeOf(context).height;
    final padding = MediaQuery.paddingOf(context);

    return Container(
      height: height - 12,
      decoration: BoxDecoration(
        color: p.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.border, width: 1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -90,
            left: -40,
            right: -40,
            height: 420,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.35),
                  radius: 0.72,
                  colors: [
                    p.brandAccent.withValues(alpha: 0.20),
                    p.heroTop.withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: p.textPrimary,
                          size: 26,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              'LIVE RADIO',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.2,
                                color: p.brandAccent,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'AUDENIC MUSIC ONLINE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 1.2,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: favorite ? 'Remove favorite' : 'Save favorite',
                        onPressed: () => radio.toggleFavorite(station),
                        icon: Icon(
                          favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          color: favorite ? p.brandAccent : p.iconIdle,
                          size: 23,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          SizedBox(
                            height: (height - padding.vertical - 260)
                                .clamp(180.0, 320.0)
                                .toDouble(),
                            child: Center(
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: p.brandAccent.withValues(alpha: 0.16),
                                      blurRadius: 70,
                                      spreadRadius: 14,
                                    ),
                                  ],
                                ),
                                child: RadioArtwork(
                                  station: station,
                                  size: 196,
                                  radius: 42,
                                  showLiveRing: true,
                                ),
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: p.accentSoft,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: p.brandAccent.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    LiveEqualizer(
                                      width: 11,
                                      height: 9,
                                      animate: radio.isPlaying,
                                      color: p.brandAccent,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      radio.isBuffering
                                          ? 'CONNECTING'
                                          : radio.isPlaying
                                              ? 'ON AIR'
                                              : 'PAUSED',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.4,
                                        color: p.brandAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            station.displayName,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            station.genreLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.brandAccent,
                            ),
                          ),
                          if (station.locationLabel.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              station.locationLabel,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                          if (radio.playbackError != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: p.border),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.wifi_off_rounded,
                                    size: 16,
                                    color: p.brandAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      radio.playbackError!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.textBody,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Stop radio',
                                onPressed: radio.stop,
                                icon: Icon(
                                  Icons.stop_rounded,
                                  color: p.iconIdle,
                                  size: 26,
                                ),
                              ),
                              const SizedBox(width: 28),
                              SizedBox(
                                width: 76,
                                height: 76,
                                child: FilledButton(
                                  onPressed: radio.togglePlayPause,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: p.brandAccent,
                                    foregroundColor: p.onAccent,
                                    shape: const CircleBorder(),
                                    padding: EdgeInsets.zero,
                                  ),
                                  child: radio.isBuffering
                                      ? SizedBox(
                                          width: 26,
                                          height: 26,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: p.onAccent,
                                          ),
                                        )
                                      : Icon(
                                          radio.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          size: 36,
                                        ),
                                ),
                              ),
                              const SizedBox(width: 28),
                              IconButton(
                                tooltip: 'Copy stream link',
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: station.streamUrl),
                                  );
                                  if (context.mounted) {
                                    showCleanToast(context, 'Stream link copied');
                                  }
                                },
                                icon: Icon(
                                  Icons.link_rounded,
                                  color: p.iconIdle,
                                  size: 24,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (station.qualityLabel != null)
                                _InfoChip(label: station.qualityLabel!, p: p),
                              if (station.codec != null &&
                                  station.qualityLabel != station.codec)
                                _InfoChip(label: station.codec!, p: p),
                              if (station.countryCode != null)
                                _InfoChip(label: station.countryCode!, p: p),
                              if (station.votes > 0)
                                _InfoChip(
                                  label: '${station.votes} votes',
                                  p: p,
                                ),
                            ],
                          ),
                          const SizedBox(height: 32),
                          Text(
                            'Free live radio · Powered by Radio Browser',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: p.textMuted.withValues(alpha: 0.75),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.p});

  final String label;
  final AudenicPalette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: p.textBody,
        ),
      ),
    );
  }
}
