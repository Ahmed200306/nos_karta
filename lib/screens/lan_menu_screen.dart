import 'dart:async';
import 'package:flutter/material.dart';
import '../services/lan_discovery_service.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'lan_client_screen.dart';
import 'lan_host_screen.dart';

class LanMenuScreen extends StatefulWidget {
  const LanMenuScreen({super.key});

  @override
  State<LanMenuScreen> createState() => _LanMenuScreenState();
}

class _LanMenuScreenState extends State<LanMenuScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _manualIpCtrl = TextEditingController();
  final LanDiscoveryService _discovery = LanDiscoveryService();

  List<DiscoveredRoom> _rooms = [];
  StreamSubscription<List<DiscoveredRoom>>? _sub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final savedName = await StorageService.instance.getSavedLanPlayerName();
    if (mounted && savedName.isNotEmpty) {
      _nameCtrl.text = savedName;
    }
    _sub = _discovery.roomsStream.listen((rooms) {
      if (mounted) {
        setState(() => _rooms = rooms);
      }
    });
    await _discovery.startListening();
  }

  Future<String?> _validateName() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب اسمك أولاً باش تنشئ ولا تدخل لغرفة!')),
      );
      return null;
    }
    await StorageService.instance.saveLanPlayerName(name);
    return name;
  }

  Future<void> _createRoom() async {
    final name = await _validateName();
    if (name == null || !mounted) return;
    SoundService.instance.playTap();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LanHostScreen(hostName: name),
      ),
    );
  }

  Future<void> _joinRoom(String ip, int port) async {
    final name = await _validateName();
    if (name == null || !mounted) return;
    SoundService.instance.playTap();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LanClientScreen(
          hostIp: ip,
          hostPort: port,
          playerName: name,
        ),
      ),
    );
  }

  Future<void> _joinManual() async {
    final raw = _manualIpCtrl.text.trim();
    if (raw.isEmpty) return;
    String ip = raw.replaceAll('http://', '').replaceAll('ws://', '').split('/').first;
    int port = 8080;
    if (ip.contains(':')) {
      final parts = ip.split(':');
      ip = parts[0];
      port = int.tryParse(parts[1]) ?? 8080;
    }
    await _joinRoom(ip, port);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _discovery.dispose();
    _nameCtrl.dispose();
    _manualIpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اللعب عبر الشبكة المحلية (LAN)')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'اسمك في القعدة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _nameCtrl,
                      maxLength: 20,
                      decoration: const InputDecoration(
                        hintText: 'مثلاً: أمين',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _createRoom,
                      icon: const Icon(Icons.wifi_tethering_rounded),
                      label: const Text('إنشاء غرفة جديدة (مضيف / Host)'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'شغّل نقطة اتصال (Hotspot) أو ارتبطوا بنفس Wi-Fi بلا إنترنت. لاعبو iPhone ينضمون بمسح رمز QR على شاشة المضيف.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            Row(
              children: [
                const Text(
                  'الغرف المكتشفة تلقائياً (UDP)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_rooms.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    'جاري البحث عن غرف قريبة على الشبكة المحلية...\nتأكد أن المضيف فتح الغرفة وأنكم متصلون بنفس Wi-Fi أو Hotspot.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ),
              )
            else
              for (final room in _rooms)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: AppTheme.surfaceDark,
                      child: Icon(
                        Icons.meeting_room_rounded,
                        color: AppTheme.accentEmerald,
                      ),
                    ),
                    title: Text(
                      room.roomName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      'المضيف: ${room.hostName} • ${room.playerCount} لاعبين • ${room.ip}:${room.port}',
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(74, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => _joinRoom(room.ip, room.port),
                      child: const Text('دخول'),
                    ),
                  ),
                ),

            const SizedBox(height: 16),

            // خيار إدخال الـ IP يدوياً كبديل
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'أو الدخول يدوياً بعنوان IP',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _manualIpCtrl,
                            keyboardType: TextInputType.url,
                            decoration: const InputDecoration(
                              hintText: '192.168.43.1:8080',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 90,
                          height: 50,
                          child: OutlinedButton(
                            onPressed: _joinManual,
                            child: const Text('اتصال'),
                          ),
                        ),
                      ],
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
