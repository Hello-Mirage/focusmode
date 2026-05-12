import 'dart:convert';
import 'package:http/http.dart' as http;

const _baseUrl = 'http://127.0.0.1:27463';
const _timeout = Duration(seconds: 3);

class DaemonStatus {
  final bool sessionActive;
  final String? sessionEndTime;
  final int? secondsRemaining;
  final List<String> blockedSites;
  final bool isElevated;

  DaemonStatus({
    required this.sessionActive,
    this.sessionEndTime,
    this.secondsRemaining,
    required this.blockedSites,
    required this.isElevated,
  });

  factory DaemonStatus.empty() => DaemonStatus(
        sessionActive: false,
        blockedSites: [],
        isElevated: false,
      );

  factory DaemonStatus.fromJson(Map<String, dynamic> json) {
    return DaemonStatus(
      sessionActive: json['session_active'] as bool? ?? false,
      sessionEndTime: json['session_end_time'] as String?,
      secondsRemaining: (json['seconds_remaining'] as num?)?.toInt(),
      blockedSites: (json['blocked_sites'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isElevated: json['is_elevated'] as bool? ?? false,
    );
  }
}

class ApiResponse {
  final bool success;
  final String message;
  ApiResponse({required this.success, required this.message});
}

class DaemonService {
  Future<DaemonStatus> getStatus() async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/status'))
          .timeout(_timeout);
      if (res.statusCode == 200) {
        return DaemonStatus.fromJson(jsonDecode(res.body));
      }
    } catch (_) {}
    return DaemonStatus.empty();
  }

  Future<bool> isDaemonOnline() async {
    try {
      final res = await http
          .get(Uri.parse('$_baseUrl/status'))
          .timeout(const Duration(seconds: 2));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<ApiResponse> addSite(String domain) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/sites'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'domain': domain}),
          )
          .timeout(_timeout);
      final body = jsonDecode(res.body);
      return ApiResponse(
        success: body['success'] as bool,
        message: body['message'] as String,
      );
    } catch (e) {
      return ApiResponse(success: false, message: 'Daemon offline: $e');
    }
  }

  Future<ApiResponse> removeSite(String domain) async {
    try {
      final res = await http
          .delete(Uri.parse('$_baseUrl/sites/$domain'))
          .timeout(_timeout);
      final body = jsonDecode(res.body);
      return ApiResponse(
        success: body['success'] as bool,
        message: body['message'] as String,
      );
    } catch (e) {
      return ApiResponse(success: false, message: 'Daemon offline: $e');
    }
  }

  Future<ApiResponse> startSession(int durationSecs) async {
    try {
      final res = await http
          .post(
            Uri.parse('$_baseUrl/session/start'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'duration_secs': durationSecs}),
          )
          .timeout(_timeout);
      final body = jsonDecode(res.body);
      return ApiResponse(
        success: body['success'] as bool,
        message: body['message'] as String,
      );
    } catch (e) {
      return ApiResponse(success: false, message: 'Daemon offline: $e');
    }
  }

  Future<ApiResponse> stopSession() async {
    try {
      final res = await http
          .post(Uri.parse('$_baseUrl/session/stop'))
          .timeout(_timeout);
      final body = jsonDecode(res.body);
      return ApiResponse(
        success: body['success'] as bool,
        message: body['message'] as String,
      );
    } catch (e) {
      return ApiResponse(success: false, message: 'Daemon offline: $e');
    }
  }

  Future<ApiResponse> emergencyRevert() async {
    try {
      final res = await http
          .post(Uri.parse('$_baseUrl/revert'))
          .timeout(_timeout);
      final body = jsonDecode(res.body);
      return ApiResponse(
        success: body['success'] as bool,
        message: body['message'] as String,
      );
    } catch (e) {
      return ApiResponse(success: false, message: 'Daemon offline: $e');
    }
  }
}
