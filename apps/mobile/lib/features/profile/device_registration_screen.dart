import 'package:flutter/material.dart';

import '../../core/widgets/floating_top_bar.dart';
import '../../services/device_service.dart';

class DeviceRegistrationScreen extends StatefulWidget {
  const DeviceRegistrationScreen({super.key});

  @override
  State<DeviceRegistrationScreen> createState() =>
      _DeviceRegistrationScreenState();
}

class _DeviceRegistrationScreenState extends State<DeviceRegistrationScreen> {
  final _deviceService = DeviceService();
  String? _installationId;
  bool _loading = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _loadId();
  }

  Future<void> _loadId() async {
    final id = await _deviceService.getOrCreateInstallationId();
    if (mounted) setState(() => _installationId = id);
  }

  Future<void> _register() async {
    setState(() {
      _loading = true;
      _status = null;
    });
    try {
      final result = await _deviceService.registerCurrentDevice();
      if (mounted) {
        setState(() => _status = 'Device status: $result');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _status = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final masked = _installationId == null
        ? 'Loading...'
        : '${_installationId!.substring(0, 8)}••••${_installationId!.substring(_installationId!.length - 4)}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const FloatingTopBar(
              title: 'Device Registration',
              showBackButton: true,
              showProfileAction: false,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Installation ID',
                                style: Theme.of(context).textTheme.titleSmall),
                            const SizedBox(height: 6),
                            Text(
                              masked,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text('Platform: ${_deviceService.platform}'),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_status != null) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(_status!),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    FilledButton(
                      onPressed: _loading ? null : _register,
                      child: Text(
                          _loading ? 'Registering...' : 'Register This Device'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
