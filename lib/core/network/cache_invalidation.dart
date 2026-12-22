/// Returns the GET cache prefixes that a mutation (POST/PATCH/DELETE) to
/// [endpoint] can make stale.
///
/// Returns `null` when the whole cache must be cleared. That is kept for auth
/// and session changes only (login, register, logout, pro auth). Returns an
/// empty list when the mutation does not affect any cached GET response.
List<String>? invalidationPrefixesForMutation(String endpoint) {
  final path = endpoint.split('?').first.split('#').first;
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  if (segments.isEmpty) return null;
  final top = segments.first.toLowerCase();

  switch (top) {
    case 'auth':
    case 'pro-auth':
      // Session change: the token and the visible data can all change.
      return null;
    case 'orders':
      return const ['/orders', '/appointments', '/users'];
    case 'appointments':
      return const ['/appointments', '/orders'];
    case 'parcels':
      return const ['/parcels', '/pro'];
    case 'rides':
      return const ['/rides'];
    case 'car-rentals':
      return const ['/car-rentals'];
    case 'messages':
      return const ['/messages'];
    case 'notifications':
      return const ['/notifications'];
    case 'users':
      return const ['/users'];
    case 'payments':
      return const ['/orders', '/payments'];
    case 'admin':
      return const ['/admin'];
    case 'catalog':
      return const ['/catalog'];
    case 'promotions':
      return const ['/promotions'];
    case 'version':
      return const ['/version'];
    case 'media':
    case 'realtime':
    case 'health':
      return const [];
    case 'pro':
      // `/pro/:userId/<action>`: refresh that pro account's cached data and
      // the public resource that the action can change.
      if (segments.length < 2) return const ['/pro'];
      final prefixes = <String>['/pro/${segments[1]}'];
      final rest = segments.skip(2).join('/').toLowerCase();
      if (rest.contains('ride')) prefixes.add('/rides');
      if (rest.contains('deliver') || rest.contains('parcel')) {
        prefixes.add('/parcels');
      }
      if (rest.contains('order')) prefixes.add('/orders');
      if (rest.contains('doctor') || rest.contains('appointment')) {
        prefixes.add('/appointments');
        prefixes.add('/catalog/doctors');
      }
      if (rest.contains('restaurant') || rest.contains('menu')) {
        prefixes.add('/catalog/restaurants');
      }
      if (rest.contains('shopping') ||
          rest.contains('shop') ||
          rest.contains('pharmacy')) {
        prefixes.add('/catalog/products');
      }
      if (rest.contains('laundry') ||
          rest.contains('home-service') ||
          rest.contains('provider')) {
        prefixes.add('/catalog');
      }
      return prefixes;
    default:
      return ['/$top'];
  }
}
