import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:weather_app/data/data_source/remote/home.api.dart';
import 'package:weather_app/data/repository_impl/home.repository_impl.dart';
import 'package:weather_app/domain/usecase/home.usecase.dart';
import 'package:weather_app/presentation/pages/home/bloc/location_bloc/location_bloc.dart';
import 'package:weather_app/presentation/pages/home/bloc/weather_bloc/weather_bloc.dart';

import '../../../common/utils/constants.dart';
import '../../../common/utils/rest_client/rest_client.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final Dio dio = RestClient().getDio;

    return MultiBlocProvider(
      providers: [
        /// ..케스케이드 표기법으로 연속적으로 메서드를 호출하거나 속성을 설정하르 수 있게 합니다.
        /// add 메서드는 bloc에 이벤트를 추가하는 메서드 입니다.
        BlocProvider(
          create: (_) => LocationBloc()..add(GetCurrentLocation()),
        ),
        BlocProvider(
          create: (_) =>
              WeatherBloc(HomeUsecase(HomeRespositoryImpl(HomeApi(dio))))
                ..add(FetchWeather('', '')),
        ),
      ],
      child: HomeView(),
    );
  }
}

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<LocationBloc, LocationState>(
      listener: (context, locationState) {
        if (locationState.status == Status.success) {
          context.read<WeatherBloc>().add(
            FetchWeather(
                locationState.latitude.toString(),
                locationState.longitude.toString(),
            ),
          );
        }
      },
      child: BlocBuilder<WeatherBloc, WeatherState>(
        builder: (context, state) {
          return Scaffold(
            appBar: AppBar(
              title: Text('홈'),
            ),
            body: Center(
              child: state.status == Status.success
                  ? Text('Weather: 가져옴 : ${state.weatherResult.toString()}')
                  : state.status == Status.loading
                  ? CircularProgressIndicator()
                  : Text('날씨 정보를 불러오세요'),
            ),
          );
        },
      ),
    );
  }
}