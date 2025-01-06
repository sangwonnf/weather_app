

import 'package:weather_app/domain/usecase/remote/remote.usecase.dart';

import '../repository/home_repository.dart';

class HomeUsecase {
  final HomeRepository _homeRepository;
  HomeUsecase(this._homeRepository);

  Future execute({required RemoteUsecase usecase}) {
    return usecase.call(_homeRepository);
  }
}

