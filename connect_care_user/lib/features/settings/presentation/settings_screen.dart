import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _darkModeEnabled = false;

  void _showInfo(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Preferences',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: const Text('Notifications'),
              subtitle: const Text('Receive app notifications'),
              value: _notificationsEnabled,
              onChanged: (value) {
                setState(() {
                  _notificationsEnabled = value;
                });
              },
            ),
          ),

          Card(
            child: SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: const Text('Dark Mode'),
              subtitle: const Text('Change app appearance'),
              value: _darkModeEnabled,
              onChanged: (value) {
                setState(() {
                  _darkModeEnabled = value;
                });
                _showInfo(
                  'Demo Setting',
                  'Dark Mode preference is currently a UI demo. '
                      'Theme switching will be connected later.',
                );
              },
            ),
          ),

          const SizedBox(height: 24),
          const Text(
            'Account & Security',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Privacy & Security'),
              subtitle: const Text('Privacy information and security'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                _showInfo(
                  'Privacy & Security',
                  'Security and privacy controls will be connected '
                      'to the secure backend later.',
                );
              },
            ),
          ),

          const SizedBox(height: 24),
          const Text(
            'About',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About ConnectCare'),
              subtitle: const Text('Care. Connect. Grow.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                _showInfo(
                  'ConnectCare',
                  'ConnectCare helps people connect with support '
                      'and care services.\n\nCare. Connect. Grow.',
                );
              },
            ),
          ),

          const Card(
            child: ListTile(
              leading: Icon(Icons.app_settings_alt_outlined),
              title: Text('App Version'),
              subtitle: Text('Version 1.0.0 Demo'),
            ),
          ),

          const SizedBox(height: 20),
          Center(
            child: Text(
              'ConnectCare • Care. Connect. Grow.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
