import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class BLEProvisioningPage extends StatefulWidget {
  const BLEProvisioningPage({Key? key}) : super(key: key);

  @override
  State<BLEProvisioningPage> createState() => _BLEProvisioningPageState();
}

class _BLEProvisioningPageState extends State<BLEProvisioningPage> {
  final TextEditingController ssidController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  final List<ScanResult> scanResults = [];
  BluetoothDevice? connectedDevice;
  BluetoothCharacteristic? writeChar;
  StreamSubscription<List<ScanResult>>? _scanSub;
  bool isScanning = false;

  Future<bool> _ensureBlePermissions() async {
    // Require only BLE permissions; request location optionally (older Android).
    final requiredPerms = <Permission>[
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
    ];

    final statuses = await requiredPerms.request();
    final scanGranted = statuses[Permission.bluetoothScan]?.isGranted == true;
    final connectGranted =
        statuses[Permission.bluetoothConnect]?.isGranted == true;

    // Handle permanently denied: guide user to settings
    final scanPermanentlyDenied =
        statuses[Permission.bluetoothScan]?.isPermanentlyDenied == true;
    final connectPermanentlyDenied =
        statuses[Permission.bluetoothConnect]?.isPermanentlyDenied == true;
    if ((scanPermanentlyDenied || connectPermanentlyDenied)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content:
                  Text('Enable Bluetooth permissions in system settings.')),
        );
      }
      await openAppSettings();
      final recheckScan = await Permission.bluetoothScan.isGranted;
      final recheckConnect = await Permission.bluetoothConnect.isGranted;
      return recheckScan && recheckConnect;
    }

    // Request location but don't fail scan if denied (needed on API <= 30)
    if (!await Permission.locationWhenInUse.isGranted) {
      await Permission.locationWhenInUse.request();
    }

    return scanGranted && connectGranted;
  }

  Future<void> startScan() async {
    // Ensure permissions at runtime
    final ok = await _ensureBlePermissions();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Bluetooth permissions required to scan.')),
        );
      }
      return;
    }

    // Ensure Bluetooth is ON
    final adapterState = await FlutterBluePlus.adapterState.first;
    if (adapterState != BluetoothAdapterState.on) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Turn on Bluetooth to scan.')),
        );
      }
      return;
    }

    scanResults.clear();
    await FlutterBluePlus.startScan(timeout: const Duration(seconds: 5));
    if (!mounted) return;
    setState(() => isScanning = true);

    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.scanResults.listen((results) {
      if (!mounted) return;
      setState(() {
        scanResults
          ..clear()
          ..addAll(results.where((r) => r.device.name.contains('ESP32_CAM')));
      });
    }, onDone: () {
      if (mounted) setState(() => isScanning = false);
    });
  }

  Future<void> connectToDevice(BluetoothDevice device) async {
    try {
      await device.connect();
      setState(() => connectedDevice = device);

      final services = await device.discoverServices();
      for (final s in services) {
        for (final c in s.characteristics) {
          if (c.properties.write) {
            writeChar = c;
            break;
          }
        }
        if (writeChar != null) break;
      }

      if (writeChar == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No writable characteristic found.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection failed: $e')),
        );
      }
    }
  }

  Future<void> sendCredentials() async {
    if (writeChar == null) return;
    final data = 'SSID:${ssidController.text};PASS:${passwordController.text}';
    try {
      await writeChar!.write(data.codeUnits, withoutResponse: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Credentials sent to ESP32')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Write failed: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _scanSub?.cancel();
    ssidController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ESP32 BLE Provisioning')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: connectedDevice == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ElevatedButton(
                    onPressed: isScanning ? null : startScan,
                    child: Text(isScanning ? 'Scanning...' : 'Scan for ESP32'),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: ListView.builder(
                      itemCount: scanResults.length,
                      itemBuilder: (context, index) {
                        final result = scanResults[index];
                        return ListTile(
                          title: Text(result.device.name.isEmpty
                              ? 'Unknown'
                              : result.device.name),
                          subtitle: Text(result.device.id.toString()),
                          trailing: const Icon(Icons.bluetooth_searching),
                          onTap: () {
                            connectToDevice(result.device);
                          },
                        );
                      },
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Connected to ${connectedDevice!.name}'),
                  const SizedBox(height: 16),
                  TextField(
                    controller: ssidController,
                    decoration: const InputDecoration(labelText: 'Wi-Fi SSID'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: passwordController,
                    decoration:
                        const InputDecoration(labelText: 'Wi-Fi Password'),
                    obscureText: true,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: sendCredentials,
                    child: const Text('Send Credentials'),
                  ),
                ],
              ),
      ),
    );
  }
}
