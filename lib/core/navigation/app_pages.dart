import 'package:book_app/core/navigation/app_shell.dart';
import 'package:book_app/features/account/auth_page.dart';
import 'package:book_app/features/welcome/welcome_page.dart';
import 'package:get/get.dart';

abstract final class Routes {
  static const home = '/home';
  static const welcome = '/welcome';
  static const signIn = '/sign-in';
  static const register = '/register';
}

abstract final class AppPages {
  static final pages = <GetPage<void>>[
    GetPage(name: Routes.home, page: () => const AppShell()),
    GetPage(name: Routes.welcome, page: () => const WelcomePage()),
    GetPage(name: Routes.signIn, page: () => const AuthPage(isNew: false)),
    GetPage(name: Routes.register, page: () => const AuthPage(isNew: true)),
  ];
}

/// Back to the tabs from anywhere, also when the app opened with the welcome.
void goHome() {
  var isThere = false;
  Get.until((route) {
    isThere = route.settings.name == Routes.home;
    return isThere || route.isFirst;
  });
  if (!isThere) Get.offAllNamed<void>(Routes.home);
}
