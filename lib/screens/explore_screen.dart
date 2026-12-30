import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/radio_station.dart';
import '../state/radio_controller.dart';
import '../theme/app_tokens.dart';
import '../widgets/error_state_card.dart';
import '../widgets/radio_artwork.dart';
import '../widgets/radio_player.dart';

/// Audenic Explore Online — free live radio powered by the Radio Browser API.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.active = true});

  /// When hosted in an IndexedStack, load only after this tab becomes visible.
  final bool active;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final radio = context.read<RadioController>();
    _searchController.addListener(() => setState(() {}));
    if (widget.active) {
      unawaited(radio.initialize());
      unawaited(radio.load());
    }
  }

  @override
  void didUpdateWidget(ExploreScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      final radio = context.read<RadioController>();
      unawaited(radio.initialize());
      unawaited(radio.load());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 420), () {
      if (mounted) unawaited(context.read<RadioController>().setQuery(value));
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    unawaited(context.read<RadioController>().setQuery(''));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radio = context.watch<RadioController>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Explore Online',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.5,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: p.accentSoft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: p.brandAccent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            'FREE RADIO',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: p.brandAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Live stations from every corner of the world',
                      style: TextStyle(fontSize: 12, color: p.textMuted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh stations',
                onPressed: radio.isLoading ? null : radio.retry,
                icon: Icon(
                  Icons.refresh_rounded,
                  color: radio.isLoading ? p.iconIdle : p.textPrimary,
                  size: 21,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              _debounce?.cancel();
              unawaited(radio.setQuery(value));
            },
            style: TextStyle(fontSize: 14, color: p.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search stations, genres, or moods…',
              prefixIcon: Icon(Icons.search_rounded, color: p.iconIdle, size: 21),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      onPressed: _clearSearch,
                      icon: Icon(Icons.close_rounded, color: p.iconIdle, size: 18),
                    )
                  : null,
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final (section, label, icon) = switch (index) {
                0 => (RadioSection.featured, 'Featured', Icons.auto_awesome_rounded),
                1 => (RadioSection.trending, 'Trending', Icons.trending_up_rounded),
                2 => (RadioSection.favorites, 'Favorites', Icons.favorite_rounded),
                _ => (RadioSection.recent, 'Recent', Icons.history_rounded),
              };
              final active = radio.section == section && !radio.hasFilters;
              return _FilterChip(
                label: label,
                icon: icon,
                active: active,
                p: p,
                onTap: () => unawaited(radio.setSection(section)),
              );
            },
          ),
        ),
        if (radio.tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: radio.tags.take(18).length + (radio.hasFilters ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, index) {
                if (radio.hasFilters && index == 0) {
                  return _TagChip(
                    label: 'Clear filters',
                    active: true,
                    p: p,
                    onTap: radio.clearFilters,
                    clear: true,
                  );
                }
                final tag = radio.tags[index - (radio.hasFilters ? 1 : 0)];
                final active = radio.selectedTag?.toLowerCase() ==
                    tag.name.toLowerCase();
                return _TagChip(
                  label: _prettyTag(tag.name),
                  active: active,
                  p: p,
                  onTap: () => unawaited(radio.setTag(tag.name)),
                );
              },
            ),
          ),
        ],
        if (radio.countries.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 30,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: radio.countries.take(14).length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, index) {
                if (index == 0) {
                  final active = radio.selectedCountry == null;
                  return _CountryChip(
                    label: 'All countries',
                    active: active,
                    p: p,
                    onTap: () => unawaited(radio.setCountry(null)),
                  );
                }
                final country = radio.countries[index - 1];
                final active = radio.selectedCountry == country.code;
                return _CountryChip(
                  label: country.name.length > 18
                      ? '${country.name.substring(0, 17)}…'
                      : country.name,
                  active: active,
                  p: p,
                  onTap: () => unawaited(radio.setCountry(country.code)),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollUpdateNotification &&
                  notification.metrics.extentAfter < 240) {
                unawaited(radio.loadMore());
              }
              return false;
            },
            child: _buildBody(context, p, radio),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    AudenicPalette p,
    RadioController radio,
  ) {
    if (radio.isLoading && radio.stations.isEmpty) {
      return _buildSkeleton(p);
    }
    if (radio.error != null && radio.stations.isEmpty) {
      return ErrorStateCard(
        title: 'No signal from the radio directory',
        message: radio.error!,
        onRetry: radio.retry,
      );
    }
    if (radio.stations.isEmpty) {
      final title = radio.hasFilters
          ? 'No stations match your filters'
          : switch (radio.section) {
              RadioSection.favorites => 'No favorite stations yet',
              RadioSection.recent => 'No recently played stations',
              _ => 'No stations found',
            };
      final description = radio.hasFilters
          ? 'Try a different search, genre, or country to discover more live radio.'
          : switch (radio.section) {
              RadioSection.favorites =>
                'Tap the heart on any station to keep your favorites here for instant access.',
              RadioSection.recent =>
                'Stations you tune in to will appear here so you can get back to them fast.',
              _ => 'Try a different search, genre, or country to discover more live radio.',
            };
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.radio_rounded, size: 40, color: p.brandAccent.withValues(alpha: 0.7)),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.textMuted),
              ),
              if (radio.hasFilters) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: radio.clearFilters,
                  child: const Text('Clear filters'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final showHero = !radio.hasFilters &&
        radio.section == RadioSection.featured &&
        radio.stations.length > 1;
    final list = showHero ? radio.stations.sublist(1) : radio.stations;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: list.length + (showHero ? 1 : 0) + 1,
      itemBuilder: (context, index) {
        if (showHero && index == 0) {
          return _FeaturedHero(station: radio.stations.first, radio: radio);
        }
        final adjusted = index - (showHero ? 1 : 0);
        if (adjusted == list.length) {
          return _footer(radio);
        }
        final station = list[adjusted];
        final isCurrent = radio.currentStation?.id == station.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _StationCard(
            station: station,
            isCurrent: isCurrent,
            isPlaying: isCurrent && radio.isPlaying,
            isBuffering: isCurrent && radio.isBuffering,
            isFavorite: radio.isFavorite(station),
            onPlay: () => unawaited(radio.playStation(station)),
            onFavorite: () => unawaited(radio.toggleFavorite(station)),
            onOpen: () => isCurrent ? RadioNowPlayingSheet.open(context) : null,
          ),
        );
      },
    );
  }

  Widget _footer(RadioController radio) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Center(
        child: radio.isLoadingMore
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.brandAccent),
              )
            : Text(
                'Free live radio · Powered by Radio Browser',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: p.textMuted),
              ),
      ),
    );
  }

  Widget _buildSkeleton(AudenicPalette p) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 5,
      itemBuilder: (_, _) => Container(
        height: 74,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
          border: Border.all(color: p.border),
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: p.subtle,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(height: 12, width: 150, color: p.subtle),
                  const SizedBox(height: 8),
                  Container(height: 9, width: 100, color: p.subtle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _prettyTag(String tag) {
    final cleaned = tag.replaceAll('-', ' ').trim();
    if (cleaned.isEmpty) return tag;
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.p,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final AudenicPalette p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? p.brandAccent : p.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? p.onAccent : p.textBody,
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active ? p.onAccent : p.textBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.label,
    required this.active,
    required this.p,
    required this.onTap,
    this.clear = false,
  });

  final String label;
  final bool active;
  final AudenicPalette p;
  final VoidCallback onTap;
  final bool clear;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? p.accentSoft : p.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: active ? p.brandAccent.withValues(alpha: 0.5) : p.border,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (clear) ...[
                Icon(Icons.close_rounded, size: 13, color: p.brandAccent),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active ? p.brandAccent : p.textBody,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountryChip extends StatelessWidget {
  const _CountryChip({
    required this.label,
    required this.active,
    required this.p,
    required this.onTap,
  });

  final String label;
  final bool active;
  final AudenicPalette p;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? p.brandAccent : p.textMuted,
                decoration: active ? TextDecoration.underline : null,
                decorationColor: p.brandAccent,
                decorationThickness: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedHero extends StatelessWidget {
  const _FeaturedHero({required this.station, required this.radio});

  final RadioStation station;
  final RadioController radio;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isCurrent = radio.currentStation?.id == station.id;
    final playing = isCurrent && radio.isPlaying;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.heroTop,
            p.surface,
            p.canvas,
          ],
        ),
        border: Border.all(color: p.brandAccent.withValues(alpha: 0.30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    p.brandAccent.withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 11,
                            color: p.brandAccent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'FEATURED STATION',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                              color: p.brandAccent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => radio.toggleFavorite(station),
                      icon: Icon(
                        radio.isFavorite(station)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 19,
                        color: radio.isFavorite(station)
                            ? p.brandAccent
                            : p.iconIdle,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    RadioArtwork(station: station, size: 64, radius: 16),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            station.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            [
                              station.genreLabel,
                              if (station.countryCode != null)
                                station.countryCode!,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => radio.playStation(station),
                    style: FilledButton.styleFrom(
                      backgroundColor: p.brandAccent,
                      foregroundColor: p.onAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: isCurrent && radio.isBuffering
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.onAccent,
                            ),
                          )
                        : Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 20,
                          ),
                    label: Text(
                      playing
                          ? 'Pause live radio'
                          : isCurrent
                              ? 'Resume live radio'
                              : 'Listen live',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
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
}

class _StationCard extends StatelessWidget {
  const _StationCard({
    required this.station,
    required this.isCurrent,
    required this.isPlaying,
    required this.isBuffering,
    required this.isFavorite,
    required this.onPlay,
    required this.onFavorite,
    this.onOpen,
  });

  final RadioStation station;
  final bool isCurrent;
  final bool isPlaying;
  final bool isBuffering;
  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onFavorite;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: isCurrent ? p.surface : p.surface.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
      child: InkWell(
        onTap: onOpen ?? onPlay,
        borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AudenicPalette.radiusCard),
            border: Border.all(
              color: isCurrent
                  ? p.brandAccent.withValues(alpha: 0.55)
                  : p.border,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              RadioArtwork(station: station, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (isPlaying) ...[
                          LiveEqualizer(
                            width: 12,
                            height: 10,
                            color: p.brandAccent,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            station.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isCurrent ? p.brandAccent : p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      station.genreLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.textMuted),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (station.countryCode != null) ...[
                          Text(
                            station.countryCode!,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                        if (station.qualityLabel != null) ...[
                          if (station.countryCode != null)
                            Text('  ·  ', style: TextStyle(fontSize: 10, color: p.iconIdle)),
                          Text(
                            station.qualityLabel!,
                            style: TextStyle(fontSize: 10, color: p.textMuted),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
                onPressed: onFavorite,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 19,
                  color: isFavorite ? p.brandAccent : p.iconIdle,
                ),
              ),
              IconButton(
                tooltip: isPlaying ? 'Pause' : 'Play live',
                onPressed: onPlay,
                icon: isBuffering
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.brandAccent,
                        ),
                      )
                    : Icon(
                        isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_rounded,
                        size: 30,
                        color: isCurrent ? p.brandAccent : p.textPrimary,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
