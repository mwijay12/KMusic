import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../app_brand.dart';
import '../models/video_short.dart';
import '../theme/app_tokens.dart';
import 'liquid_glass.dart';

/// A memory-bounded Reels feed: only the visible item owns a video controller.
class ShortsFeed extends StatefulWidget {
  const ShortsFeed({
    super.key,
    required this.videos,
    this.active = true,
    this.onSoundEnabled,
  });

  final List<VideoShort> videos;
  final bool active;
  final VoidCallback? onSoundEnabled;

  @override
  State<ShortsFeed> createState() => _ShortsFeedState();
}

class _ShortsFeedState extends State<ShortsFeed>
    with WidgetsBindingObserver {
  late final PageController _pageController;
  VideoPlayerController? _videoController;
  int _index = 0;
  int _loadToken = 0;
  String? _loadedId;
  bool _loading = false;
  bool _ready = false;
  bool _error = false;
  bool _playing = false;
  bool _muted = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _loadCurrent();
    });
  }

  @override
  void didUpdateWidget(covariant ShortsFeed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.videos.isEmpty) {
      _loadToken++;
      _loadedId = null;
      _index = 0;
      _releaseController();
      return;
    }
    if (_index >= widget.videos.length) _index = widget.videos.length - 1;
    final currentId = widget.videos[_index].id;
    if (currentId != _loadedId) _loadCurrent();
    if (widget.active != oldWidget.active) {
      if (widget.active) {
        if (_ready) _play();
      } else {
        _videoController?.pause();
        if (mounted) setState(() => _playing = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _videoController?.pause();
      if (mounted) setState(() => _playing = false);
    } else if (state == AppLifecycleState.resumed && widget.active && _ready) {
      _play();
    }
  }

  Future<void> _releaseController() async {
    final old = _videoController;
    _videoController = null;
    _ready = false;
    _playing = false;
    if (old == null) return;
    try {
      await old.pause();
    } catch (_) {}
    try {
      await old.dispose();
    } catch (_) {}
  }

  Future<void> _loadCurrent() async {
    final token = ++_loadToken;
    await _releaseController();
    if (!mounted) return;
    if (widget.videos.isEmpty || !widget.active) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final video = widget.videos[_index];
    _loadedId = video.id;
    setState(() {
      _loading = true;
      _error = false;
    });

    final next = VideoPlayerController.file(
      File(video.filePath),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _videoController = next;
    try {
      await next.initialize().timeout(const Duration(seconds: 12));
      if (token != _loadToken ||
          !mounted ||
          !widget.active ||
          _videoController != next) {
        await next.dispose();
        return;
      }
      next.setLooping(true);
      await next.setVolume(0);
      _muted = true;
      await next.play();
      if (token != _loadToken || !mounted) return;
      setState(() {
        _loading = false;
        _ready = true;
        _playing = next.value.isPlaying;
        _error = false;
      });
    } catch (_) {
      if (token != _loadToken || !mounted) return;
      setState(() {
        _loading = false;
        _ready = false;
        _playing = false;
        _error = true;
      });
    }
  }

  void _onPageChanged(int index) {
    if (!mounted || index == _index) return;
    setState(() => _index = index);
    _loadCurrent();
  }

  void _play() {
    final controller = _videoController;
    if (controller == null || !widget.active) return;
    controller.play();
    if (mounted) setState(() => _playing = true);
  }

  void _togglePlay() {
    if (_error) {
      _loadCurrent();
      return;
    }
    final controller = _videoController;
    if (controller == null || !_ready) return;
    if (controller.value.isPlaying) {
      controller.pause();
      setState(() => _playing = false);
    } else {
      _play();
    }
  }

  Future<void> _toggleSound() async {
    final controller = _videoController;
    if (controller == null || !_ready) return;
    final nextMuted = !_muted;
    await controller.setVolume(nextMuted ? 0 : 1);
    if (!mounted) return;
    setState(() => _muted = nextMuted);
    if (!nextMuted) widget.onSoundEnabled?.call();
  }

  @override
  void dispose() {
    _loadToken++;
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    final controller = _videoController;
    _videoController = null;
    if (controller != null) {
      controller.pause();
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.videos.isEmpty) return const SizedBox.shrink();
    return PageView.builder(
      controller: _pageController,
      itemCount: widget.videos.length,
      onPageChanged: _onPageChanged,
      physics: const PageScrollPhysics(),
      allowImplicitScrolling: true,
      itemBuilder: (context, index) {
        final video = widget.videos[index];
        final active = index == _index;
        final showVideo =
            active && _ready && _videoController != null && !_error;
        return _ShortReelTile(
          video: video,
          active: active,
          videoController: showVideo ? _videoController : null,
          loading: active && _loading,
          error: active && _error,
          playing: active && _playing,
          muted: _muted,
          onTogglePlay: active ? _togglePlay : null,
          onToggleSound: active ? _toggleSound : null,
        );
      },
    );
  }
}

class _ShortReelTile extends StatelessWidget {
  const _ShortReelTile({
    required this.video,
    required this.active,
    required this.videoController,
    required this.loading,
    required this.error,
    required this.playing,
    required this.muted,
    required this.onTogglePlay,
    required this.onToggleSound,
  });

  final VideoShort video;
  final bool active;
  final VideoPlayerController? videoController;
  final bool loading;
  final bool error;
  final bool playing;
  final bool muted;
  final VoidCallback? onTogglePlay;
  final VoidCallback? onToggleSound;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final controller = videoController;
    return RepaintBoundary(
      child: Semantics(
        label: '${video.title}, vertical video',
        button: active,
        child: SizedBox.expand(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF111318),
                  p.canvas,
                  Colors.black,
                ],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (controller != null)
                  Center(
                    child: AspectRatio(
                      aspectRatio: controller.value.aspectRatio,
                      child: VideoPlayer(controller),
                    ),
                  )
                else
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AudenicEmblem(size: 64),
                        const SizedBox(height: 14),
                        Text(
                          error
                              ? 'This video could not be opened'
                              : loading
                              ? 'Loading vertical video…'
                              : 'Swipe to browse vertical videos',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: p.textMuted,
                          ),
                        ),
                        if (error)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: IconButton(
                              onPressed: onTogglePlay,
                              icon: const Icon(Icons.refresh_rounded),
                              tooltip: 'Retry video',
                            ),
                          ),
                      ],
                    ),
                  ),
                if (controller != null && active)
                  Center(
                    child: IconButton.filled(
                      onPressed: onTogglePlay,
                      icon: Icon(
                        playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      ),
                      tooltip: playing ? 'Pause video' : 'Play video',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.42),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(52, 52),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    ignoring: true,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 70, 20, 24),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black87,
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            video.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            '${video.folderPath}${video.durationLabel.isEmpty ? '' : ' · ${video.durationLabel}'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (active && controller != null)
                  Positioned(
                    right: 16,
                    bottom: 112,
                    child: LiquidGlassContainer(
                      borderRadius: 26,
                      blur: 10,
                      padding: const EdgeInsets.all(3),
                      child: IconButton(
                        onPressed: onToggleSound,
                        icon: Icon(
                          muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                          color: Colors.white,
                        ),
                        tooltip: muted ? 'Unmute video' : 'Mute video',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
