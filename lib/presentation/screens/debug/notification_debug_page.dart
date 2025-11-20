import 'package:flutter/material.dart';
import 'package:overlay_support/overlay_support.dart';
import '../../../core/services/notification_service.dart';

/// Simple screen to demo fetching FCM token and in-app notification.
class NotificationDebugPage extends StatefulWidget {
  const NotificationDebugPage({super.key});

  @override
  State<NotificationDebugPage> createState() => _NotificationDebugPageState();
}

class _NotificationDebugPageState extends State<NotificationDebugPage> {
  String? _token;
  bool _loading = false;

  Future<void> _fetchToken() async {
    setState(() => _loading = true);
    final token = await NotificationService().getDeviceToken();
    setState(() {
      _token = token;
      _loading = false;
    });
    if (token != null && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Token copied to console')));
    }
  }

  void _showInAppDemo() {
    showSimpleNotification(
      const Text('In-App Notification Demo'),
      subtitle: const Text('This shows when the app is in foreground'),
      background: Colors.teal.shade700,
      foreground: Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification Debug')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton(
              onPressed: _loading ? null : _fetchToken,
              child: Text(_loading ? 'Fetching token...' : 'Get FCM Token'),
            ),
            const SizedBox(height: 12),
            SelectableText(
              _token == null ? 'Token: (none yet)' : 'Token: $_token',
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _showInAppDemo,
              child: const Text('Show In-App Notification Demo'),
            ),
          ],
        ),
      ),
    );
  }
}

