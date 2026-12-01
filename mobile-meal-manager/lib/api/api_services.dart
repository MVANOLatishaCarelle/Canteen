import '../core/api_client.dart';
import 'auth_api.dart';
import 'budget_api.dart';
import 'consumption_api.dart';
import 'daily_meal_api.dart';
import 'debt_api.dart';
import 'employee_api.dart';
import 'identification_api.dart';
import 'me_api.dart';
import 'order_api.dart';
import 'product_api.dart';
import 'report_api.dart';
import 'settings_api.dart';
import 'user_api.dart';

/// Regroupe le client HTTP et tous les services d'accès à l'API, pour ne
/// fournir qu'un seul objet aux providers (via `Provider` / `context.read`).
class ApiServices {
  ApiServices(this.client)
      : auth = AuthApi(client),
        employees = EmployeeApi(client),
        products = ProductApi(client),
        dailyMeals = DailyMealApi(client),
        orders = OrderApi(client),
        consumptions = ConsumptionApi(client),
        reports = ReportApi(client),
        settings = SettingsApi(client),
        identifications = IdentificationApi(client),
        users = UserApi(client),
        budgets = BudgetApi(client),
        debts = DebtApi(client),
        me = MeApi(client);

  final ApiClient client;
  final AuthApi auth;
  final EmployeeApi employees;
  final ProductApi products;
  final DailyMealApi dailyMeals;
  final OrderApi orders;
  final ConsumptionApi consumptions;
  final ReportApi reports;
  final SettingsApi settings;
  final IdentificationApi identifications;
  final UserApi users;
  final BudgetApi budgets;
  final DebtApi debts;
  final MeApi me;
}
