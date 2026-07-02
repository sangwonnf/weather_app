import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/theme/app_text_styles.dart';

/// 위치 추가 바텀시트 — 토스 스타일
///
/// 화면 하단에서 올라오는 둥근 시트. 도시명/국가/좌표를 입력받습니다.
class AddLocationDialog extends StatefulWidget {
  final Function(String name, String country, double latitude, double longitude) onAdd;

  const AddLocationDialog({super.key, required this.onAdd});

  @override
  State<AddLocationDialog> createState() => _AddLocationDialogState();
}

class _AddLocationDialogState extends State<AddLocationDialog> {
  final _nameController = TextEditingController();
  final _countryController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _nameController.dispose();
    _countryController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    super.dispose();
  }

  void _onAdd() {
    if (_formKey.currentState!.validate()) {
      widget.onAdd(
        _nameController.text.trim(),
        _countryController.text.trim(),
        double.parse(_latitudeController.text.trim()),
        double.parse(_longitudeController.text.trim()),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // 키보드 위로 시트 밀어 올리기
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.radiusXXL)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPaddingH,
              AppSizes.spaceS,
              AppSizes.screenPaddingH,
              AppSizes.spaceL,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 그래버
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: AppSizes.spaceL),
                      decoration: BoxDecoration(
                        color: AppColors.grey300,
                        borderRadius: BorderRadius.circular(AppSizes.radiusFull),
                      ),
                    ),
                  ),
                  Text('위치 추가', style: AppTextStyles.headlineSmall),
                  const SizedBox(height: AppSizes.spaceL),
                  _label('도시 이름'),
                  _field(
                    controller: _nameController,
                    hint: '예: 서울',
                    validator: (v) => (v == null || v.trim().isEmpty) ? '도시 이름을 입력해 주세요' : null,
                  ),
                  const SizedBox(height: AppSizes.spaceM),
                  _label('국가'),
                  _field(
                    controller: _countryController,
                    hint: '예: 대한민국',
                    validator: (v) => (v == null || v.trim().isEmpty) ? '국가를 입력해 주세요' : null,
                  ),
                  const SizedBox(height: AppSizes.spaceM),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('위도'),
                            _field(
                              controller: _latitudeController,
                              hint: '37.5665',
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true, signed: true),
                              validator: (v) => _validateCoord(v, -90, 90),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSizes.spaceM),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('경도'),
                            _field(
                              controller: _longitudeController,
                              hint: '126.9780',
                              keyboardType:
                                  const TextInputType.numberWithOptions(decimal: true, signed: true),
                              validator: (v) => _validateCoord(v, -180, 180),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSizes.spaceM),
                  _infoBox(),
                  const SizedBox(height: AppSizes.spaceL),
                  SizedBox(
                    height: AppSizes.buttonHeightL,
                    child: FilledButton(onPressed: _onAdd, child: const Text('추가하기')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSizes.spaceS, left: 2),
      child: Text(text, style: AppTextStyles.labelLarge),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      style: AppTextStyles.bodyLarge,
      decoration: InputDecoration(hintText: hint),
      validator: validator,
    );
  }

  String? _validateCoord(String? value, double min, double max) {
    if (value == null || value.trim().isEmpty) return '값을 입력해 주세요';
    final parsed = double.tryParse(value.trim());
    if (parsed == null) return '숫자만 입력해 주세요';
    if (parsed < min || parsed > max) return '$min ~ $max 범위로 입력해 주세요';
    return null;
  }

  Widget _infoBox() {
    return Container(
      padding: const EdgeInsets.all(AppSizes.paddingM),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 18),
          const SizedBox(width: AppSizes.spaceS),
          Expanded(
            child: Text(
              '정확한 위도·경도를 입력하면 더 정확한 날씨를 받아볼 수 있어요',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.primaryDark),
            ),
          ),
        ],
      ),
    );
  }
}
