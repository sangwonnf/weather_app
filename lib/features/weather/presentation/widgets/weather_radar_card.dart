import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/errors/failures.dart';
import '../../application/providers/weather_providers.dart';
import '../../domain/entities/weather_radar_frame.dart';
import '../background/scene_foreground.dart';
import 'glass_card.dart';

class WeatherRadarCard extends ConsumerStatefulWidget {
  final SceneForeground fg;
  final bool isThumbnail;
  final bool isFullScreen;
  final VoidCallback? onOpenDetails;

  const WeatherRadarCard({
    super.key,
    required this.fg,
    this.isThumbnail = false,
    this.isFullScreen = false,
    this.onOpenDetails,
  }) : assert(!isThumbnail || !isFullScreen);

  @override
  ConsumerState<WeatherRadarCard> createState() => _WeatherRadarCardState();
}

class _WeatherRadarCardState extends ConsumerState<WeatherRadarCard>
    with WidgetsBindingObserver {
  Timer? _playTimer;
  var _selectedIndex = -1;
  var _isPlaying = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _isPlaying) {
      setState(_stopPlayback);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopPlayback();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(weatherRadarFramesProvider);
    // Home thumbnail hides on failure (missing key, unsubscribed API) instead of an error card.
    if (widget.isThumbnail && state.hasError) return const SizedBox.shrink();
    final isDarkTheme = Theme.of(context).brightness == Brightness.dark;
    final fsBg = isDarkTheme
        ? AppColors.smokedBackground
        : AppColors.lightGlassBackground;
    final content = Material(
      color: widget.isFullScreen ? fsBg : Colors.transparent,
      child: state.when(
        loading: () => _buildLoading(isDarkTheme),
        error: (error, _) => _buildError(error, isDarkTheme),
        data: (frames) => _buildData(frames, isDarkTheme),
      ),
    );

    if (widget.isFullScreen) return content;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
      child: GlassCard(
        radius: AppSizes.radiusXL,
        tint: widget.fg.glassTint,
        borderColor: widget.fg.glassBorder,
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        child: content,
      ),
    );
  }

  Widget _buildLoading(bool isDarkTheme) {
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final textSec = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    if (widget.isFullScreen) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: accent,
              strokeWidth: 2,
            ),
            const SizedBox(height: AppSizes.spaceS),
            Text(
              AppStrings.radarLoading,
              style: AppTextStyles.bodySmall.copyWith(color: textSec),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: AppSizes.spaceM),
        SizedBox(
          height: 180,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  color: widget.fg.accentButter,
                  strokeWidth: 2,
                ),
                const SizedBox(height: AppSizes.spaceS),
                Text(
                  AppStrings.radarLoading,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: widget.fg.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildError(Object error, bool isDarkTheme) {
    final isApiKeyMissing = error is Failure && error.code == FailureCode.validation;
    final message = isApiKeyMissing
        ? AppStrings.radarApiKeyRequired
        : AppStrings.radarLoadFailed;
    final fsAccent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final fsTextSec = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    if (widget.isFullScreen) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.screenPaddingH,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                message,
                style: AppTextStyles.bodyMedium.copyWith(color: fsTextSec),
                textAlign: TextAlign.center,
              ),
              if (!isApiKeyMissing) ...[
                const SizedBox(height: AppSizes.spaceM),
                TextButton.icon(
                  onPressed: () => ref.invalidate(weatherRadarFramesProvider),
                  style: TextButton.styleFrom(foregroundColor: fsAccent),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(AppStrings.retry),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: AppSizes.spaceM),
        SizedBox(
          height: 120,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: widget.fg.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (!isApiKeyMissing) ...[
                  const SizedBox(height: AppSizes.spaceXS),
                  TextButton.icon(
                    onPressed: () => ref.invalidate(weatherRadarFramesProvider),
                    style: TextButton.styleFrom(
                      foregroundColor: widget.fg.accentButter,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 16,
                      color: widget.fg.accentButter,
                    ),
                    label: Text(
                      AppStrings.retry,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: widget.fg.accentButter,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildData(List<WeatherRadarFrame> frames, bool isDarkTheme) {
    if (frames.isEmpty) {
      return _buildError(const NetworkFailure(), isDarkTheme);
    }

    final selectedIndex = _selectedIndex < 0 || _selectedIndex >= frames.length
        ? 0
        : _selectedIndex;
    final frame = widget.isThumbnail ? frames.first : frames[selectedIndex];
    if (widget.isFullScreen) {
      return _buildFullScreenData(frames, selectedIndex, frame, isDarkTheme);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(),
        const SizedBox(height: 12),
        _buildRadarImage(frame),
        if (!widget.isThumbnail) ...[
          const SizedBox(height: AppSizes.spaceS),
          _buildTimeline(frames, selectedIndex, frame),
        ],
      ],
    );
  }

  Widget _buildHeader() {
    final title = Text(
      AppStrings.radar,
      style: AppTextStyles.titleMedium.copyWith(
        color: widget.fg.textPrimary,
        fontWeight: FontWeight.w700,
      ),
    );

    if (widget.isThumbnail && widget.onOpenDetails != null) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(child: title),
          Semantics(
            button: true,
            label: AppStrings.radarDetails,
            child: TextButton(
              onPressed: widget.onOpenDetails,
              style: TextButton.styleFrom(
                foregroundColor: widget.fg.accentButter,
                minimumSize: const Size(
                  64,
                  AppSizes.listItemDenseHeight,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
              ),
              child: const Text(AppStrings.radarDetails),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: title),
        Text(
          AppStrings.radarInterval,
          style: AppTextStyles.labelSmall.copyWith(
            color: widget.fg.textTertiary,
          ),
        ),
      ],
    );
  }

  Widget _buildRadarImage(WeatherRadarFrame frame) {
    final image = Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          frame.imageBytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              AppStrings.radarImageUnavailable,
              style: AppTextStyles.bodySmall.copyWith(
                color: widget.fg.textSecondary,
              ),
            ),
          ),
        ),
        if (widget.isThumbnail)
          Positioned(
            left: AppSizes.spaceS,
            bottom: AppSizes.spaceS,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: widget.fg.glassTint,
                borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                border: Border.all(color: widget.fg.glassBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: widget.fg.accentSage,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _formatTime(frame.time),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: widget.fg.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    final radarBox = ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.radiusL),
      child: ColoredBox(
        color: widget.fg.isDark
            ? Colors.black.withValues(alpha: 0.22)
            : Colors.black.withValues(alpha: 0.05),
        child: AspectRatio(
          aspectRatio: widget.isThumbnail ? 1 : 16 / 9,
          // Inset keeps the rounded clip off the image's top-left title.
          child: widget.isThumbnail
              ? Padding(padding: const EdgeInsets.all(AppSizes.spaceS), child: image)
              : image,
        ),
      ),
    );

    if (widget.isThumbnail && widget.onOpenDetails != null) {
      return GestureDetector(
        onTap: widget.onOpenDetails,
        behavior: HitTestBehavior.opaque,
        child: radarBox,
      );
    }

    return radarBox;
  }

  Widget _buildFullScreenData(
    List<WeatherRadarFrame> frames,
    int selectedIndex,
    WeatherRadarFrame frame,
    bool isDarkTheme,
  ) {
    return Column(
      children: [
        Expanded(child: _buildFullScreenRadarImage(frame, isDarkTheme)),
        _buildFullScreenControls(frames, selectedIndex, frame, isDarkTheme),
      ],
    );
  }

  Widget _buildFullScreenRadarImage(
    WeatherRadarFrame frame,
    bool isDarkTheme,
  ) {
    return ColoredBox(
      color: isDarkTheme ? AppColors.smokedBackground : AppColors.lightGlassBackground,
      child: InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        child: SizedBox.expand(
          child: Image.memory(
            frame.imageBytes,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Center(
              child: Text(
                AppStrings.radarImageUnavailable,
                style: AppTextStyles.bodySmall.copyWith(
                  color: isDarkTheme
                      ? AppColors.smokedTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFullScreenControls(
    List<WeatherRadarFrame> frames,
    int selectedIndex,
    WeatherRadarFrame frame,
    bool isDarkTheme,
  ) {
    final currentTime = frames.first.time;
    final surface = isDarkTheme ? AppColors.smokedSurface : AppColors.lightGlassSurface;
    final surfaceElevated = isDarkTheme
        ? AppColors.smokedSurfaceElevated
        : AppColors.lightGlassSurfaceElevated;
    final border = isDarkTheme ? AppColors.smokedBorder : AppColors.lightGlassTileBorder;
    final track = isDarkTheme ? AppColors.smokedTrack : AppColors.lightTrack;
    final textPrimary = isDarkTheme
        ? AppColors.smokedTextPrimary
        : AppColors.lightTextPrimary;
    final textSecondary = isDarkTheme
        ? AppColors.smokedTextSecondary
        : AppColors.lightTextSecondary;
    final textTertiary = isDarkTheme
        ? AppColors.smokedTextTertiary
        : AppColors.lightTextTertiary;
    final accent = isDarkTheme ? AppColors.accentButter : AppColors.lightAccentButter;
    final onAccent = isDarkTheme ? AppColors.smokedBackground : AppColors.white;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPaddingH,
            AppSizes.spaceM,
            AppSizes.screenPaddingH,
            AppSizes.spaceS,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton.filled(
                    onPressed: frames.length < 2
                        ? null
                        : () => _togglePlayback(frames.length),
                    tooltip: _isPlaying ? AppStrings.radarPause : AppStrings.radarPlay,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(48),
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      disabledBackgroundColor: surfaceElevated,
                      disabledForegroundColor: textTertiary,
                    ),
                    icon: Icon(
                      _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                  ),
                  const SizedBox(width: AppSizes.spaceM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatTime(frame.time),
                          style: AppTextStyles.titleLarge.copyWith(
                            color: textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _formatForecastOffset(frame.time, currentTime),
                          style: AppTextStyles.labelMedium.copyWith(
                            color: textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceElevated,
                      borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                      border: Border.all(color: border),
                    ),
                    child: Text(
                      '${selectedIndex + 1} / ${frames.length}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              if (frames.length > 1) ...[
                const SizedBox(height: AppSizes.spaceS),
                Slider(
                  value: selectedIndex.toDouble(),
                  min: 0,
                  max: (frames.length - 1).toDouble(),
                  divisions: frames.length - 1,
                  label: _formatTime(frame.time),
                  semanticFormatterCallback: (value) {
                    final selectedFrame = frames[value.round()];
                    return '${_formatTime(selectedFrame.time)}, '
                        '${_formatForecastOffset(selectedFrame.time, currentTime)}';
                  },
                  onChanged: (value) {
                    if (_isPlaying) _stopPlayback();
                    setState(() => _selectedIndex = value.round());
                  },
                  activeColor: accent,
                  inactiveColor: track,
                ),
                Row(
                  children: [
                    Text(
                      AppStrings.radarCurrent,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: textTertiary,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _formatFrameInterval(frames),
                        style: AppTextStyles.labelSmall.copyWith(
                          color: textTertiary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Text(
                      _formatForecastOffset(frames.last.time, currentTime),
                      style: AppTextStyles.labelSmall.copyWith(
                        color: textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeline(
    List<WeatherRadarFrame> frames,
    int selectedIndex,
    WeatherRadarFrame frame,
  ) {
    if (frames.length < 2) {
      return Align(
        alignment: Alignment.centerRight,
        child: Text(
          _formatTime(frame.time),
          style: AppTextStyles.labelSmall.copyWith(
            color: widget.fg.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    return Row(
      children: [
        IconButton(
          onPressed: () => _togglePlayback(frames.length),
          tooltip: _isPlaying ? AppStrings.radarPause : AppStrings.radarPlay,
          icon: Icon(
            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
          color: widget.fg.accentButter,
          visualDensity: VisualDensity.compact,
        ),
        Expanded(
          child: Slider(
            value: selectedIndex.toDouble(),
            min: 0,
            max: (frames.length - 1).toDouble(),
            divisions: frames.length - 1,
            onChanged: (value) {
              if (_isPlaying) _stopPlayback();
              setState(() => _selectedIndex = value.round());
            },
            activeColor: widget.fg.accentButter,
            inactiveColor: widget.fg.trackColor,
          ),
        ),
        Text(
          _formatTime(frame.time),
          style: AppTextStyles.labelSmall.copyWith(
            color: widget.fg.textSecondary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  void _togglePlayback(int frameCount) {
    if (_isPlaying) {
      setState(_stopPlayback);
      return;
    }

    setState(() {
      _isPlaying = true;
      if (_selectedIndex < 0) _selectedIndex = 0;
    });
    _playTimer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      if (!mounted) return;
      final currentCount =
          ref.read(weatherRadarFramesProvider).valueOrNull?.length ?? frameCount;
      if (currentCount < 2) {
        setState(_stopPlayback);
        return;
      }
      setState(() {
        _selectedIndex = (_selectedIndex + 1) % currentCount;
      });
    });
  }

  void _stopPlayback() {
    _playTimer?.cancel();
    _playTimer = null;
    _isPlaying = false;
  }

  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  String _formatForecastOffset(DateTime time, DateTime currentTime) {
    final minutes = time.difference(currentTime).inMinutes;
    if (minutes <= 0) return AppStrings.radarCurrent;
    return '$minutes${AppStrings.radarMinutesLaterSuffix}';
  }

  String _formatFrameInterval(List<WeatherRadarFrame> frames) {
    if (frames.length < 2) return AppStrings.radarInterval;
    final minutes = frames[1].time.difference(frames.first.time).inMinutes.abs();
    if (minutes == 0) return AppStrings.radarInterval;
    return '$minutes${AppStrings.radarMinuteIntervalSuffix}';
  }
}
