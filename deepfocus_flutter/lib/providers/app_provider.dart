import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../services/daemon_service.dart';

class AppProvider extends ChangeNotifier {
  final DaemonService _daemon;

  DaemonStatus _status = DaemonStatus.empty();
  bool _daemonOnline = false;
  bool _loading = false;
  String? _lastMessage;

  DaemonStatus get status => _status;
  bool get daemonOnline => _daemonOnline;
  bool get loading => _loading;
  String? get lastMessage => _lastMessage;
  bool get sessionActive => _status.sessionActive;
  List<String> get blockedSites => _status.blockedSites;
  int? get secondsRemaining => _status.secondsRemaining;

  Timer? _pollTimer;

  AppProvider(this._daemon) {
    _startPolling();
  }

  void _startPolling() {
    _refresh();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  Future<void> _refresh() async {
    final online = await _daemon.isDaemonOnline();
    if (online != _daemonOnline) {
      _daemonOnline = online;
      notifyListeners();
    }
    if (online) {
      final s = await _daemon.getStatus();
      _status = s;
      notifyListeners();
    }
  }

  Future<bool> _ensureDaemonOnline() async {
    if (_daemonOnline && _status.isElevated) return true;

    // Prompt for admin privileges and start the daemon
    try {
      // First, forcefully stop any non-elevated or orphaned daemon that might block the port
      Process.runSync('powershell', [
        '-Command',
        'Stop-Process -Name "deepfocus_daemon" -Force -ErrorAction SilentlyContinue'
      ]);

      final exeDir = Platform.resolvedExecutable.replaceAll(RegExp(r'\\[^\\]+$'), '');
      final daemonPath = '$exeDir\\deepfocus_daemon.exe';
      Process.runSync('powershell', [
        '-Command',
        'Start-Process "$daemonPath" -WindowStyle Hidden -Verb RunAs'
      ]);
    } catch (e) {
      _lastMessage = 'Failed to launch daemon: $e';
      return false;
    }
    
    // Poll for up to 15 seconds to give the user time to approve UAC
    bool online = false;
    for (int i = 0; i < 30; i++) {
      await Future.delayed(const Duration(milliseconds: 500));
      online = await _daemon.isDaemonOnline();
      if (online) {
        // Also verify that the newly started daemon is indeed elevated
        final s = await _daemon.getStatus();
        if (s.isElevated) {
          _status = s;
          online = true;
          break;
        } else {
          online = false; // Keep polling/waiting if it came online but isn't elevated yet
        }
      }
    }

    if (!online) {
      _lastMessage = 'Daemon did not start or UAC was denied.';
      return false;
    }
    
    _daemonOnline = true;
    notifyListeners();
    return true;
  }

  Future<bool> addSite(String domain) async {
    _setLoading(true);
    if (!await _ensureDaemonOnline()) {
      _setLoading(false);
      return false;
    }
    final res = await _daemon.addSite(domain);
    _lastMessage = res.message;
    _setLoading(false);
    if (res.success) await _refresh();
    return res.success;
  }

  Future<bool> removeSite(String domain) async {
    _setLoading(true);
    if (!await _ensureDaemonOnline()) {
      _setLoading(false);
      return false;
    }
    final res = await _daemon.removeSite(domain);
    _lastMessage = res.message;
    _setLoading(false);
    if (res.success) await _refresh();
    return res.success;
  }

  Future<bool> startSession(int durationSecs) async {
    _setLoading(true);
    if (!await _ensureDaemonOnline()) {
      _setLoading(false);
      return false;
    }
    final res = await _daemon.startSession(durationSecs);
    _lastMessage = res.message;
    _setLoading(false);
    if (res.success) await _refresh();
    return res.success;
  }

  Future<bool> stopSession() async {
    _setLoading(true);
    if (!await _ensureDaemonOnline()) {
      _setLoading(false);
      return false;
    }
    final res = await _daemon.stopSession();
    _lastMessage = res.message;
    _setLoading(false);
    if (res.success) await _refresh();
    return res.success;
  }

  Future<bool> emergencyRevert() async {
    _setLoading(true);
    if (!await _ensureDaemonOnline()) {
      _setLoading(false);
      return false;
    }
    final res = await _daemon.emergencyRevert();
    _lastMessage = res.message;
    _setLoading(false);
    if (res.success) await _refresh();
    return res.success;
  }

  void _setLoading(bool v) {
    _loading = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}
