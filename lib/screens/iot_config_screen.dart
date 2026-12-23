import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:wifi_scan/wifi_scan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/services.dart';

class IoTConfigScreen extends StatefulWidget {
  const IoTConfigScreen({super.key});

  @override
  _IoTConfigScreenState createState() => _IoTConfigScreenState();
}

class _IoTConfigScreenState extends State<IoTConfigScreen> {
  final _apSSIDController = TextEditingController();
  final _apPasswordController = TextEditingController(text: '12345678');
  final _wifiPasswordController = TextEditingController();
  final _locationController = TextEditingController();

  // SharedPreferences keys (samakan dengan project Anda)
  final String _prefsKeySelectedDryer = 'selected_dryer_id';
  final String _prefsKeySelectedMitra = 'selected_mitra_id';

  String? _errorMessage;
  bool _isLoading = false;
  bool _isConnectedToIoT = false;
  List<String> _accessPoints = [];
  List<String> _wifiNetworks = [];
  String? _selectedAP;
  String? _selectedWifi;
  String? _currentSSID;
  int? _dryerId;
  int _mitraId = 1; // default 1 jika tidak ada di prefs

  static const platform = MethodChannel('com.example.graindryer/wifi_settings');

  @override
  void initState() {
    super.initState();
    _loadIds();
    _checkWifiAndPermissions();
    _wifiPasswordController.addListener(_updateButtonState);
    _locationController.addListener(_updateButtonState);
  }

  @override
  void dispose() {
    _apSSIDController.dispose();
    _apPasswordController.dispose();
    _wifiPasswordController.removeListener(_updateButtonState);
    _wifiPasswordController.dispose();
    _locationController.removeListener(_updateButtonState);
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadIds() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _dryerId = prefs.getInt(_prefsKeySelectedDryer);
      _mitraId = prefs.getInt(_prefsKeySelectedMitra) ?? 1;
    });
    if (_dryerId == null) {
      setState(() {
        _errorMessage = 'Dryer ID tidak ditemukan di SharedPreferences.';
      });
    }
  }

  void _updateButtonState() => setState(() {});

  Future<void> _openWifiSettings() async {
    try {
      await platform.invokeMethod('openWifiSettings');
    } catch (e) {
      setState(() => _errorMessage = 'Gagal membuka pengaturan WiFi: $e');
    }
  }

  Future<bool> _isWifiEnabled() async {
    try {
      bool? isEnabled = await platform.invokeMethod('isWifiEnabled');
      return isEnabled ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkWifiAndPermissions() async {
    bool isWifiEnabled = await _isWifiEnabled();
    if (!isWifiEnabled && mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('WiFi Perangkat Tidak Diaktifkan'),
          content: const Text('Silakan aktifkan WiFi di pengaturan perangkat.'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _openWifiSettings();
                if (await _isWifiEnabled()) {
                  _checkPermissionsAndScan();
                }
              },
              child: const Text('Buka WiFi'),
            ),
          ],
        ),
      );
      return;
    }
    _checkPermissionsAndScan();
  }

  Future<void> _checkPermissionsAndScan() async {
    Map<Permission, PermissionStatus> statuses = await [
      Permission.locationWhenInUse,
      Permission.nearbyWifiDevices,
    ].request();

    if (statuses[Permission.locationWhenInUse]!.isGranted &&
        statuses[Permission.nearbyWifiDevices]!.isGranted) {
      bool isLocationEnabled = await Permission.location.serviceStatus.isEnabled;
      if (!isLocationEnabled && mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Layanan Lokasi Dinonaktifkan'),
            content: const Text('Silakan aktifkan layanan lokasi di pengaturan perangkat.'),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  try {
                    await platform.invokeMethod('openLocationSettings');
                    if (await Permission.location.serviceStatus.isEnabled) {
                      _scanWiFi();
                    }
                  } catch (e) {
                    setState(() => _errorMessage = 'Gagal membuka pengaturan lokasi: $e');
                  }
                },
                child: const Text('Buka Pengaturan Lokasi'),
              ),
            ],
          ),
        );
        return;
      }
      _scanWiFi();
    } else {
      setState(() => _errorMessage = 'Izin lokasi & WiFi diperlukan untuk scan perangkat IoT.');
    }
  }

  Future<void> _scanWiFi() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _accessPoints = [];
      _wifiNetworks = [];
      _selectedAP = null;
      _apSSIDController.clear();
    });

    try {
      final canScan = await WiFiScan.instance.canGetScannedResults(askPermissions: true);
      if (canScan != CanGetScannedResults.yes) {
        setState(() => _errorMessage = 'Tidak dapat memindai jaringan WiFi: $canScan');
        return;
      }

      final results = await WiFiScan.instance.getScannedResults();
      setState(() {
        _accessPoints = results
            .where((ap) => ap.ssid.startsWith('GrainDryer_AP_'))
            .map((ap) => ap.ssid)
            .toList();
        _wifiNetworks = results
            .where((ap) => !ap.ssid.startsWith('GrainDryer_AP_') && ap.ssid.isNotEmpty)
            .map((ap) => ap.ssid)
            .toSet()
            .toList();
        if (_accessPoints.isNotEmpty) {
          _selectedAP = _accessPoints.first;
          _apSSIDController.text = _selectedAP!;
        } else {
          _errorMessage = 'Tidak ada perangkat IoT terdeteksi.';
        }
        if (_wifiNetworks.isNotEmpty) {
          _selectedWifi = _wifiNetworks.first;
        }
      });
    } catch (e) {
      setState(() => _errorMessage = 'Gagal memindai jaringan: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<bool> _testConnection(String deviceIp) async {
    try {
      final response =
          await http.get(Uri.parse('http://$deviceIp')).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<String?> _getCurrentSSID() async {
    try {
      return await platform.invokeMethod('getCurrentSSID');
    } catch (_) {
      return null;
    }
  }

  Future<void> _connectToIoT(String ssid, String password) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _isConnectedToIoT = false;
      _currentSSID = null;
    });

    try {
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Hubungkan ke WiFi IoT'),
            content: Text(
              'Hubungkan perangkat Anda ke WiFi:\n\nSSID: $ssid\nPassword: $password',
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _openWifiSettings();
                },
                child: const Text('Buka WiFi'),
              ),
            ],
          ),
        );
      }

      int attempt = 0;
      const maxAttempts = 40;
      bool isConnected = false;

      while (attempt < maxAttempts && mounted) {
        String? cur = await _getCurrentSSID();
        setState(() => _currentSSID = cur ?? 'Tidak terhubung');

        if (cur != ssid) {
          await Future.delayed(const Duration(seconds: 3));
          attempt++;
          continue;
        }

        isConnected = await _testConnection('192.168.4.1');
        if (isConnected) break;

        await Future.delayed(const Duration(seconds: 3));
        attempt++;
      }

      if (isConnected && mounted) {
        String? cur = await _getCurrentSSID();
        if (cur != null &&
            cur.startsWith('GrainDryer_AP_') &&
            _accessPoints.contains(cur)) {
          setState(() {
            _selectedAP = cur;
            _apSSIDController.text = cur;
          });
        }
        setState(() {
          _isConnectedToIoT = true;
          _currentSSID = cur ?? ssid;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Terhubung ke $ssid')),
        );
      } else if (mounted) {
        bool stillOnAP = (await _getCurrentSSID()) == ssid;
        setState(() {
          _errorMessage = stillOnAP
              ? 'Terhubung ke $ssid, tapi gagal akses 192.168.4.1.'
              : 'Gagal terhubung ke $ssid.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Error koneksi: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _configureWiFi(
    String deviceIp,
    String ssid,
    String password,
    String location,
  ) async {
    if (_dryerId == null) {
      setState(() => _errorMessage = 'Dryer ID tidak ditemukan. Pilih dryer dahulu.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Bentuk base topic: iot/mitra{mitra_id}/dryer{dryer_id}
      final mqttTopicBase = 'iot/mitra$_mitraId/dryer$_dryerId';

      // Kirim konfigurasi ke ESP32
      final response = await http
          .post(
            Uri.parse('http://$deviceIp/config'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'ssid': ssid,
              'pass': password,
              'dryer_id': _dryerId,
              'mitra_id': _mitraId,
              'location': location,
              'device_name': _selectedAP ?? 'GrainDryerPanel',
              'mqtt_topic_base': mqttTopicBase,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Konfigurasi tersimpan. Perangkat reboot & konek.')),
        );
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.pop(context);
      } else {
        setState(() => _errorMessage =
            'Gagal mengkonfigurasi WiFi: ${response.statusCode}, ${response.body}');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Error saat mengkonfigurasi WiFi: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Konfigurasi Alat IoT', style: TextStyle(fontSize: 22)),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFE6F4EA), Color(0xFFE6F0FA)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ListView(
            children: [
              if (_accessPoints.isEmpty) ...[
                const Text(
                  'Tidak ada perangkat IoT terdeteksi.',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Color(0xFF1E3A8A)),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _isLoading ? null : _scanWiFi,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Segarkan Jaringan'),
                ),
              ] else ...[
                const Text(
                  'Pilih Perangkat IoT',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Color(0xFF1E3A8A)),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedAP,
                        hint: const Text('Pilih Perangkat IoT'),
                        items: _accessPoints.map((ssid) {
                          return DropdownMenuItem<String>(
                            value: ssid,
                            child: Text(ssid),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedAP = value;
                            _apSSIDController.text = value!;
                            _isConnectedToIoT = false;
                          });
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Color(0xFF1E3A8A)),
                      onPressed: _isLoading ? null : _scanWiFi,
                      tooltip: 'Segarkan Jaringan',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _apSSIDController,
                  decoration: const InputDecoration(labelText: 'SSID Perangkat IoT'),
                  enabled: false,
                ),
                TextField(
                  controller: _apPasswordController,
                  decoration: const InputDecoration(labelText: 'Kata Sandi Perangkat IoT'),
                  obscureText: true,
                  enabled: false,
                ),
                const SizedBox(height: 10),
                ElevatedButton(
                  onPressed: _isLoading || _selectedAP == null
                      ? null
                      : () => _connectToIoT(_selectedAP!, _apPasswordController.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E3A8A),
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Hubungkan ke Perangkat IoT'),
                ),
                if (_isLoading) ...[
                  const SizedBox(height: 10),
                  Text(
                    'WiFi saat ini: ${_currentSSID ?? "Memeriksa..."}',
                    style: const TextStyle(color: Color(0xFF1E3A8A), fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: _openWifiSettings,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E3A8A),
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Buka WiFi Kembali'),
                  ),
                ],
                if (_isConnectedToIoT) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Konfigurasi WiFi Target',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Color(0xFF1E3A8A)),
                  ),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedWifi,
                    hint: const Text('Pilih WiFi Target'),
                    items: _wifiNetworks.map((ssid) {
                      return DropdownMenuItem<String>(
                        value: ssid,
                        child: Text(ssid),
                      );
                    }).toList(),
                    onChanged: (value) => setState(() => _selectedWifi = value),
                  ),
                  TextField(
                    controller: _wifiPasswordController,
                    decoration: const InputDecoration(labelText: 'Kata Sandi WiFi Target'),
                    obscureText: true,
                  ),
                  TextField(
                    controller: _locationController,
                    decoration: const InputDecoration(labelText: 'Lokasi Perangkat'),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _isLoading ||
                            _selectedWifi == null ||
                            _wifiPasswordController.text.isEmpty ||
                            _locationController.text.isEmpty ||
                            _dryerId == null
                        ? null
                        : () => _configureWiFi(
                              '192.168.4.1',
                              _selectedWifi!,
                              _wifiPasswordController.text,
                              _locationController.text,
                            ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isLoading ||
                              _selectedWifi == null ||
                              _wifiPasswordController.text.isEmpty ||
                              _locationController.text.isEmpty ||
                              _dryerId == null
                          ? Colors.grey
                          : const Color(0xFF1E3A8A),
                      foregroundColor: Colors.white,
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text('Simpan Konfigurasi'),
                  ),
                ],
              ],
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
