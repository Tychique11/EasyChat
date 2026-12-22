/// Noms de routes partagés. Les membres les utilisent au lieu de chaînes libres.
abstract final class AppRoutes {
  static const home = '/';
  static const language = '/language';
  static const login = '/login';
  static const register = '/register';
  static const profileSetup = '/profile-setup';
  static const profile = '/profile';
  static const settings = '/settings';

  static const feed = '/feed';
  static const postCreate = '/post/create';

  static const conversations = '/conversations';
  static const notifications = '/notifications';
  static const chat = '/chat';
  static const call = '/call';
}
