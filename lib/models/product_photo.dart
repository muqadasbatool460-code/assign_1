/// Bundled original, fictional product photographs. Upgrade only the exact
/// old bundled illustration paths. Never override a merchant's custom image.
/// Demo variants keep their existing Firestore IDs and get distinct photographs.
const _illustrationPhotos = <String, String>{
  'assets/products/headphones.png': 'assets/products/photo-wireless-headphones.jpg',
  'assets/products/smart-watch.png': 'assets/products/photo-smart-watch.jpg',
  'assets/products/backpack.png': 'assets/products/photo-everyday-backpack.jpg',
  'assets/products/sneakers.png': 'assets/products/photo-casual-sneakers.jpg',
  'assets/products/speaker.png': 'assets/products/photo-portable-speaker.jpg',
  'assets/products/bottle.png': 'assets/products/photo-insulated-bottle.jpg',
  'assets/products/mouse.png': 'assets/products/photo-wireless-mouse.jpg',
  'assets/products/lamp.png': 'assets/products/photo-led-desk-lamp.jpg',
};

const _demoPhotos = <String, (String, String)>{
  'shopease-demo-wireless-headphones': ('assets/products/headphones.png', 'assets/products/photo-wireless-headphones.jpg'),
  'shopease-demo-smart-watch': ('assets/products/smart-watch.png', 'assets/products/photo-smart-watch.jpg'),
  'shopease-demo-everyday-backpack': ('assets/products/backpack.png', 'assets/products/photo-everyday-backpack.jpg'),
  'shopease-demo-casual-sneakers': ('assets/products/sneakers.png', 'assets/products/photo-casual-sneakers.jpg'),
  'shopease-demo-portable-speaker': ('assets/products/speaker.png', 'assets/products/photo-portable-speaker.jpg'),
  'shopease-demo-insulated-bottle': ('assets/products/bottle.png', 'assets/products/photo-insulated-bottle.jpg'),
  'shopease-demo-wireless-mouse': ('assets/products/mouse.png', 'assets/products/photo-wireless-mouse.jpg'),
  'shopease-demo-led-desk-lamp': ('assets/products/lamp.png', 'assets/products/photo-led-desk-lamp.jpg'),
  'shopease-demo-studio-headphones': ('assets/products/headphones.png', 'assets/products/photo-studio-headphones.jpg'),
  'shopease-demo-fitness-watch': ('assets/products/smart-watch.png', 'assets/products/photo-fitness-watch.jpg'),
  'shopease-demo-travel-backpack': ('assets/products/backpack.png', 'assets/products/photo-travel-backpack.jpg'),
  'shopease-demo-walking-sneakers': ('assets/products/sneakers.png', 'assets/products/photo-walking-sneakers.jpg'),
  'shopease-demo-mini-speaker': ('assets/products/speaker.png', 'assets/products/photo-mini-speaker.jpg'),
  'shopease-demo-travel-bottle': ('assets/products/bottle.png', 'assets/products/photo-travel-bottle.jpg'),
  'shopease-demo-compact-mouse': ('assets/products/mouse.png', 'assets/products/photo-compact-mouse.jpg'),
};

String resolveProductImage(String source, {String? productId}) {
  final demo = _demoPhotos[productId];
  if (demo != null && source == demo.$1) return demo.$2;
  return _illustrationPhotos[source] ?? source;
}
