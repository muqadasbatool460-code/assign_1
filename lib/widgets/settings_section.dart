// Retain Flutter's in-SDK Material types until a coordinated UI migration.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import '../services/settings_actions.dart';
import '../theme/app_theme.dart';
import '../screens/map_preview_screen.dart';

class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key, required this.enabled, required this.onLogout,
    this.actions = const NativeSettingsActions()});
  final bool enabled;
  final Future<void> Function() onLogout;
  final SettingsActions actions;

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection> {
  bool _busy = false;

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    if (_busy || !widget.enabled) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      _message(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ThemeSettingsScope.maybeOf(context);
    final active = widget.enabled && !_busy;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 32),
      const Divider(),
      const SizedBox(height: 12),
      Text('Settings', style: Theme.of(context).textTheme.titleLarge),
      if (settings != null) ...[
        SwitchListTile(
          key: const ValueKey('settings-dark-mode'),
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.dark_mode_outlined),
          title: const Text('Dark mode'),
          value: settings.darkMode,
          onChanged: active && !settings.saving ? (value) async {
            final saved = await settings.setDarkMode(value);
            if (!saved) _message('Could not save dark mode. Please try again.');
          } : null,
        ),
        if (settings.readFailed)
          const Text('Could not restore dark mode. Change the switch to save a new preference.'),
      ],
      Builder(builder: (buttonContext) => ListTile(
        key: const ValueKey('settings-share'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.share_outlined),
        title: const Text('Share ShopEase'),
        trailing: const Icon(Icons.chevron_right),
        enabled: active,
        onTap: active ? () => _run(() async {
          final render = buttonContext.findRenderObject();
          final origin = render is RenderBox && render.hasSize
              ? render.localToGlobal(Offset.zero) & render.size : null;
          await widget.actions.shareShopEase(origin);
        }, 'Could not open sharing. Please try again.') : null,
      )),
      ListTile(
        key: const ValueKey('settings-support'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.email_outlined),
        title: const Text('Contact support'),
        trailing: const Icon(Icons.chevron_right),
        enabled: active,
        onTap: active ? () => _run(() async {
          if (!await widget.actions.contactSupport()) {
            _message('No email app found');
          }
        }, 'No email app found') : null,
      ),
      ListTile(
        key: const ValueKey('settings-map-preview'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.map_outlined),
        title: const Text('Map preview'),
        trailing: const Icon(Icons.chevron_right),
        enabled: active,
        onTap: active ? () => _run(() async {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const MapPreviewScreen()));
        }, 'Could not open the map preview.') : null,
      ),
      ListTile(
        key: const ValueKey('settings-logout'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.logout),
        title: const Text('Log out'),
        enabled: active,
        onTap: active ? () => _run(widget.onLogout,
          'Could not log out. Please try again.') : null,
      ),
    ]);
  }
}
