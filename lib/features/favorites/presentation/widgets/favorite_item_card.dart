import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/entities/favorite_location.dart';
import '../../../weather/presentation/widgets/weather_icon.dart';

/// 즐겨찾기 위치 카드 — 토스 스타일
///
/// 화이트 배경 위 연한 그레이 카드. 위치명/날씨를 깔끔하게 보여주고
/// 탭하면 상세로, 삭제 버튼은 상위에서 확인 처리합니다.
class FavoriteItemCard extends StatelessWidget {
  final FavoriteLocation favorite;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const FavoriteItemCard({
    super.key,
    required this.favorite,
    required this.onRemove,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppSizes.radiusXL),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingL),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          favorite.name,
                          style: AppTextStyles.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          favorite.country,
                          style: AppTextStyles.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  _deleteButton(),
                ],
              ),
              if (favorite.hasWeatherData) ...[
                const SizedBox(height: AppSizes.spaceL),
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: WeatherIcon(condition: favorite.condition!, size: 28),
                      ),
                    ),
                    const SizedBox(width: AppSizes.spaceM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${favorite.temperature!.round()}°',
                            style: AppTextStyles.headlineMedium,
                          ),
                          if (favorite.description != null)
                            Text(
                              favorite.description!,
                              style: AppTextStyles.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    if (!favorite.isWeatherFresh)
                      const Icon(Icons.refresh_rounded, size: 18, color: AppColors.textTertiary),
                  ],
                ),
              ] else ...[
                const SizedBox(height: AppSizes.spaceM),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingM,
                    vertical: AppSizes.paddingM - 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSizes.radiusM),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cloud_outlined, size: 18, color: AppColors.textTertiary),
                      const SizedBox(width: AppSizes.spaceS),
                      Text('날씨 정보를 불러오는 중이에요', style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _deleteButton() {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onRemove,
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.close_rounded, size: 20, color: AppColors.textTertiary),
        ),
      ),
    );
  }
}
