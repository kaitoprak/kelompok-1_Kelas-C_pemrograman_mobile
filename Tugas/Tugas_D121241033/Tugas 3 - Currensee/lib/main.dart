import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/services/frankfurter_api_service.dart';
import 'core/services/local_storage_service.dart';
import 'data/datasources/frankfurter_remote_datasource.dart';
import 'data/datasources/local_cache_datasource.dart';
import 'data/repositories/currency_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = await LocalStorageService.create();
  final apiService = FrankfurterApiService();
  final repository = CurrencyRepository(
    remote: FrankfurterRemoteDatasource(apiService),
    local: LocalCacheDatasource(storage),
  );

  runApp(CurrenSeeApp(repository: repository));
}
