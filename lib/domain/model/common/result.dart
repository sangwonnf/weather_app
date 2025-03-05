
import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../common/utils/error.response.dart';

part 'result.freezed.dart';
/// freezed는 dart에서 불변객체를 쉽게 만들수 있게 도와주는 패키지이다.
/// 자동으로 여러가지 기능(copyWith, toString, hashCode)를 생성해주며 코드가 간결
/// 하고 관리가 쉬워진다.
///
/// factory는 일반적인 생성자와 다른 방식으로 동작한다. 단순히 객체를 만들기만 하는 것
/// 이 아니라 객체가 어떻게 생성될지를 결정할 수 있는 특수한 생성자이다.
@freezed
class Result<T> with _$Result {
  const factory Result.success(T data) = Success;
  const factory Result.failure(ErrorResponse error) = Error;
}
/// Result.success는 Success 클래스의 인스턴스를 반환한다.
/// Reulst.failure는 Error 클래스의 인스턴스를 반환한다.