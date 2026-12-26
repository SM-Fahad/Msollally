import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class DeviceIdentity {
  final String deviceId;
  final String deviceModel;
  final String deviceType;

  const DeviceIdentity({
    required this.deviceId,
    required this.deviceModel,
    required this.deviceType,
  });
}

/// Manages a persistent, stable device identifier (`deviceId`), `deviceModel`,
/// and `deviceType` ("mobile" | "tablet") required for Single-Device Binding
/// and Self-Service OTP Device Transfer.
class DeviceIdentityService {
  DeviceIdentityService._();

  static const String prefKey = 'persistent_device_id';
  static const String _fileName = '.msollally_device_id';

  static String? _cachedDeviceId;

  /// Returns (and creates if needed) a persistent UUIDv4 stored in both
  /// SharedPreferences and the application documents directory so session
  /// logouts or preference clears never mutate the bound device ID.
  static Future<String> getOrCreateDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }

    final prefs = await SharedPreferences.getInstance();
    String? stored = prefs.getString(prefKey)?.trim();

    File? backupFile;
    try {
      final dir = await getApplicationDocumentsDirectory();
      backupFile = File('${dir.path}/$_fileName');
      if ((stored == null || stored.isEmpty) && await backupFile.exists()) {
        final fromDisk = (await backupFile.readAsString()).trim();
        if (fromDisk.isNotEmpty) {
          stored = fromDisk;
        }
      }
    } catch (_) {}

    if (stored == null || stored.isEmpty) {
      stored = const Uuid().v4();
    }

    _cachedDeviceId = stored;

    try {
      await prefs.setString(prefKey, stored);
    } catch (_) {}

    if (backupFile != null) {
      try {
        if (!await backupFile.exists() ||
            (await backupFile.readAsString()).trim() != stored) {
          await backupFile.writeAsString(stored, flush: true);
        }
      } catch (_) {}
    }

    return stored;
  }

  static String resolveDeviceType() {
    try {
      final views = WidgetsBinding.instance.platformDispatcher.views;
      if (views.isNotEmpty) {
        final view = views.first;
        final logicalSize = view.physicalSize / view.devicePixelRatio;
        if (logicalSize.shortestSide >= 600) {
          return 'tablet';
        }
      }
    } catch (_) {}
    return 'mobile';
  }

  static String resolveDeviceModel() {
    final isTablet = resolveDeviceType() == 'tablet';
    final osVersion = _cleanOsVersion(Platform.operatingSystemVersion);
    if (Platform.isIOS) {
      final base = isTablet ? 'iPad' : 'iPhone';
      return osVersion.isEmpty ? base : '$base ($osVersion)';
    }
    if (Platform.isAndroid) {
      final base = isTablet ? 'Android Tablet' : 'Android Phone';
      return osVersion.isEmpty ? base : '$base ($osVersion)';
    }
    if (Platform.isMacOS) return 'macOS';
    if (Platform.isWindows) return 'Windows';
    if (Platform.isLinux) return 'Linux';
    return Platform.operatingSystem;
  }

  static String _cleanOsVersion(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    // Keep concise version summary (avoid overly long kernel build strings)
    final parenIdx = trimmed.indexOf('(');
    final short = parenIdx > 0 ? trimmed.substring(0, parenIdx).trim() : trimmed;
    return short.length > 40 ? short.substring(0, 40).trim() : short;
  }

  static Future<DeviceIdentity> getIdentity() async {
    final id = await getOrCreateDeviceId();
    return DeviceIdentity(
      deviceId: id,
      deviceModel: resolveDeviceModel(),
      deviceType: resolveDeviceType(),
    );
  }
}
