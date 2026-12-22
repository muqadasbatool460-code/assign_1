// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../services/order_service.dart';
import '../services/profile_service.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.cart, required this.repository, this.profileRepository});
  final CartContents cart;
  final OrderRepository repository;
  final ProfileRepository? profileRepository;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  OrderDraft? _attempt;
  String? _attemptId;
  bool _busy = false;
  bool _stale = false;
  String? _error;
  bool _loadingProfile = false;
  bool _profileFailed = false;
  final _editedFields = <String>{};
  int _profileGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadSavedProfile();
  }

  Future<void> _loadSavedProfile() async {
    final repository = widget.profileRepository;
    if (repository == null || _busy || _attempt != null) return;
    final generation = ++_profileGeneration;
    setState(() { _loadingProfile = true; _profileFailed = false; });
    try {
      final profile = await repository.loadProfile();
      if (!mounted || generation != _profileGeneration) return;
      // Never overwrite manual input, even if the user typed then erased it.
      // Once an order attempt exists, its immutable delivery data is locked.
      if (_attempt == null && !_busy) {
        void fill(String key, TextEditingController controller, String value) {
          if (!_editedFields.contains(key) && controller.text.isEmpty) {
            controller.text = value;
          }
        }
        fill('checkout-name', _name, profile.name);
        fill('checkout-phone', _phone, profile.phone);
        fill('checkout-city', _city, profile.city);
        fill('checkout-address', _address, profile.address);
      }
      setState(() => _loadingProfile = false);
    } catch (_) {
      if (!mounted || generation != _profileGeneration) return;
      setState(() { _loadingProfile = false; _profileFailed = true; });
    }
  }


  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (_busy || _stale || !widget.cart.canCheckout) return;
    if (_attempt == null) {
      if (!(_form.currentState?.validate() ?? false)) return;
      try {
        final draft = OrderDraft(cart: widget.cart, delivery: DeliveryDetails(
          name: _name.text, phone: _phone.text, city: _city.text, address: _address.text,
        ));
        _attemptId = widget.repository.newAttemptId();
        _attempt = draft;
      } on FormatException catch (e) {
        setState(() => _error = e.message);
        return;
      } catch (_) {
        setState(() => _error = 'Could not start checkout. Check your session and try again.');
        return;
      }
    }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; _error = null; });
    final OrderReceipt receipt;
    try {
      receipt = await widget.repository.placeOrder(_attemptId!, _attempt!);
    } on CartChangedException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _stale = true;
        _error = 'Your cart or product prices changed. Return to the cart and review the updated summary.';
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not confirm your order. Retry to check the same order attempt, or return to your cart and refresh. Do not add items again until you check your cart.';
      });
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop(receipt);
  }

  Widget _field(String key, String label, TextEditingController controller,
      String? Function(String?) validator, {TextInputType? keyboardType,
      int maxLines = 1, Iterable<String>? autofillHints}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      key: ValueKey(key), controller: controller,
      onChanged: (_) => _editedFields.add(key), enabled: !_busy && _attempt == null,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      keyboardType: keyboardType, maxLines: maxLines, validator: validator,
      autofillHints: autofillHints,
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    key: const ValueKey('checkout-pop-scope'),
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Form(key: _form, child: SingleChildScrollView(
          key: const ValueKey('checkout-scroll'),
          padding: const EdgeInsets.all(20), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Order summary', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          for (final item in widget.cart.items)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, style: Theme.of(context).textTheme.titleMedium),
                Wrap(spacing: 16, runSpacing: 4, children: [
                  Text('Quantity: ${item.quantity ?? '—'}'),
                  Text(formatPkr(item.lineTotalPaisa), style: Theme.of(context).textTheme.titleSmall),
                ]),
              ],
            )),
          const Divider(),
          Text('Subtotal: ${formatPkr(widget.cart.subtotalPaisa)}',
            style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          Text('Delivery information', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 14),
          if (_loadingProfile && _attempt == null) ...[
            const LinearProgressIndicator(),
            const Text('Loading saved profile… You can enter details manually.'),
            const SizedBox(height: 12),
          ],
          if (_profileFailed && _attempt == null) ...[
            const Text('Could not load saved profile. Enter delivery details manually or retry.'),
            Align(alignment: Alignment.centerLeft, child: TextButton(
              onPressed: _loadSavedProfile, child: const Text('Retry profile'))),
          ],
          _field('checkout-name', 'Full name', _name, DeliveryDetails.validateName,
            keyboardType: TextInputType.name, autofillHints: const [AutofillHints.name]),
          _field('checkout-phone', 'Phone (03xxxxxxxxx)', _phone, DeliveryDetails.validatePhone,
            keyboardType: TextInputType.phone, autofillHints: const [AutofillHints.telephoneNumber]),
          _field('checkout-city', 'City', _city, DeliveryDetails.validateCity,
            autofillHints: const [AutofillHints.addressCity]),
          _field('checkout-address', 'Street address', _address, DeliveryDetails.validateAddress,
            keyboardType: TextInputType.streetAddress, maxLines: 2,
            autofillHints: const [AutofillHints.fullStreetAddress]),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12),
            child: Semantics(liveRegion: true, child: Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)))),
          if (_busy) const LinearProgressIndicator(),
          const SizedBox(height: 12),
          ElevatedButton(key: const ValueKey('place-order'),
            onPressed: _busy || _stale || !widget.cart.canCheckout ? null : _placeOrder,
            child: Text(_busy ? 'Placing order…' : _attempt == null ? 'Place order' : 'Retry order')),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Back to cart')),
        ]))),
      ))),
    ),
  );
}
