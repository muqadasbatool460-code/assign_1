// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/profile_service.dart';
import '../widgets/settings_section.dart';

/// Retained by the main host across tab switches and ordinary rotation.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.email, required this.repository,
    this.enabled = true, this.onLogout});

  final String email;
  final ProfileRepository repository;
  final bool enabled;
  final Future<void> Function()? onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  int _generation = 0;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;
  bool _saveFailed = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _fill(UserProfile.fromMap(const {}));
      _load();
    }
  }

  void _fill(UserProfile profile) {
    _name.text = profile.name;
    _phone.text = profile.phone;
    _city.text = profile.city;
    _address.text = profile.address;
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _saving = false;
      _loadFailed = false;
      _saveFailed = false;
      _message = null;
    });
    try {
      final profile = await widget.repository.loadProfile();
      if (!mounted || generation != _generation) return;
      _fill(profile);
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _save() async {
    if (!widget.enabled || _loading || _loadFailed || _saving ||
        !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final generation = _generation;
    final profile = UserProfile(name: _name.text, phone: _phone.text,
      city: _city.text, address: _address.text);
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveFailed = false;
      _message = null;
    });
    try {
      await widget.repository.saveProfile(profile);
      if (!mounted || generation != _generation) return;
      _fill(profile);
      setState(() {
        _saving = false;
        _message = 'Profile saved';
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
        _message = 'Could not save, try again';
      });
    }
  }

  @override
  void dispose() {
    _generation++;
    _name.dispose();
    _phone.dispose();
    _city.dispose();
    _address.dispose();
    super.dispose();
  }

  Widget _field(String id, String label, TextEditingController controller,
      String? Function(String?) validator, {required IconData icon,
      TextInputType? keyboardType, int maxLines = 1}) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey(id), controller: controller,
      enabled: widget.enabled && !_saving,
      keyboardType: keyboardType, maxLines: maxLines,
      textCapitalization: keyboardType == TextInputType.phone
          ? TextCapitalization.none : TextCapitalization.words,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon),
        border: const OutlineInputBorder()),
      validator: validator,
      onChanged: (_) {
        if (_message != null) setState(() => _message = null);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: SingleChildScrollView(
        key: const ValueKey('profile-scroll'),
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CircleAvatar(radius: 32, backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
            child: const Icon(Icons.person_outline, size: 36)),
          const SizedBox(height: 12),
          Text('Profile', textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          SelectableText(widget.email, key: const ValueKey('profile-email'),
            textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_loadFailed) ...[
            const Text('Could not load your profile. Check your connection and try again.',
              textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: widget.enabled ? _load : null,
              child: const Text('Retry')),
          ] else ...[
            Form(key: _form, child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _field('profile-name', 'Full name', _name, UserProfile.validateName,
                icon: Icons.person_outline, keyboardType: TextInputType.name),
              _field('profile-phone', 'Phone (03xxxxxxxxx)', _phone,
                UserProfile.validatePhone, icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone),
              _field('profile-city', 'City', _city, UserProfile.validateCity,
                icon: Icons.location_city_outlined),
              _field('profile-address', 'Street address', _address,
                UserProfile.validateAddress, icon: Icons.home_outlined,
                keyboardType: TextInputType.streetAddress, maxLines: 2),
              ElevatedButton(key: const ValueKey('profile-save'),
                onPressed: widget.enabled && !_saving ? _save : null,
                child: const Text('Save profile')),
              if (_saving) ...[
                const SizedBox(height: 12),
                const Center(child: CircularProgressIndicator()),
              ],
              if (_message != null) ...[
                const SizedBox(height: 12),
                Semantics(liveRegion: true, child: Text(_message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _saveFailed ? theme.colorScheme.error
                    : theme.colorScheme.primary))),
              ],
            ])),
          ],
          if (widget.onLogout != null)
            SettingsSection(enabled: widget.enabled, onLogout: widget.onLogout!),
        ]),
      ),
    ));
  }
}
