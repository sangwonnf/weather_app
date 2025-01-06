import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:weather_app/data/data_source/remote/home.api.dart';
import 'package:weather_app/data/dto/home/weather_module/weather/weather.dto.dart';
import 'package:weather_app/data/repository_impl/home.repository_impl.dart';
import 'package:weather_app/domain/usecase/home.usecase.dart';
import 'package:weather_app/presentation/pages/home/bloc/location_bloc/location_bloc.dart';
import 'package:weather_app/presentation/pages/home/bloc/weather_bloc/weather_bloc.dart';

import '../../../common/utils/rest_client/rest_client.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final Dio _dio = RestClient().getDio;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => LocationBloc()..add(GetCurrentLocation()),
        ),
        BlocProvider(
          create: (_) =>
              WeatherBloc(HomeUsecase(HomeRespositoryImpl(HomeApi(_dio))))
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
    return BlocBuilder<WeatherBloc, WeatherState>(builder: (context, state) {
      return Scaffold(
        appBar: AppBar(
          title: Text('홈'),
        ),
        body: Container(),
      );
    });
  }
}
