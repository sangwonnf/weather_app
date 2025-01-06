
import 'package:weather_app/domain/repository/repository.dart';

/// 제네릭 타입 T는 Repository를 상속받는 타입이어야 한다.
/// call 메서드 Future call(T repository)는 T타입의
/// repository를 인자로 받아 실행된다.
abstract class RemoteUsecase<T extends Repository> {
  Future call(T repository);
}