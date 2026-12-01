import 'package:flutter_test/flutter_test.dart';
import 'package:weather_app/core/utils/korean_particle.dart';

void main() {
  test('받침 유무에 맞춰 을/를을 붙인다', () {
    expect(withObjectParticle('부산광역시 해운대구 중1동'), '부산광역시 해운대구 중1동을');
    expect(withObjectParticle('제주시 노형동'), '제주시 노형동을');
    expect(withObjectParticle('서울특별시 중구'), '서울특별시 중구를');
    expect(withObjectParticle('울릉군 서면'), '울릉군 서면을');
    expect(withObjectParticle('세종시 '), '세종시를');
  });

  test('한글 음절로 끝나지 않으면 병기 표기를 쓴다', () {
    expect(withObjectParticle('Seoul'), 'Seoul을(를)');
    expect(withObjectParticle('제2'), '제2을(를)');
    expect(withObjectParticle(''), '');
  });
}
