import 'dart:async';
import 'package:flutter/services.dart';
import '../models/shield_models.dart';

class ShieldBridge {
  static const MethodChannel _method =
      MethodChannel('com.callstoper.call_stoper/shield');
  static const EventChannel _events =
      EventChannel('com.callstoper.call_stoper/events');

  Stream<ShieldState> stateStream() {
    return _events.receiveBroadcastStream().map((event) {
      if (event is Map<Object?, Object?>) {
        return ShieldState.fromMap(event);
      }
      return const ShieldState();
    });
  }

  Future<ShieldState> getState() async {
    final map = await _method.invokeMapMethod<Object?, Object?>('getState');
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> setActive(bool active) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'setActive',
      {'active': active},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> setMode(ShieldMode mode) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'setMode',
      {'mode': mode.wireValue},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> updateSettings({
    bool? blockClassicCalls,
    bool? blockWhatsappCalls,
    bool? blockAllNotifications,
    bool? enableDnd,
  }) async {
    final payload = <String, dynamic>{};
    if (blockClassicCalls != null) {
      payload['blockClassicCalls'] = blockClassicCalls;
    }
    if (blockWhatsappCalls != null) {
      payload['blockWhatsappCalls'] = blockWhatsappCalls;
    }
    if (blockAllNotifications != null) {
      payload['blockAllNotifications'] = blockAllNotifications;
    }
    if (enableDnd != null) {
      payload['enableDnd'] = enableDnd;
    }
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'updateSettings',
      payload,
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> saveWhitelist(List<ContactEntry> contacts) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'saveWhitelist',
      {'contacts': contacts.map((c) => c.toMap()).toList()},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> saveBlacklist(List<ContactEntry> contacts) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'saveBlacklist',
      {'contacts': contacts.map((c) => c.toMap()).toList()},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> clearLogs() async {
    final map = await _method.invokeMapMethod<Object?, Object?>('clearLogs');
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<bool> testRule({required String name, required String phone}) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'testRule',
      {'name': name, 'phone': phone},
    );
    return (map?['blocked'] as bool?) ?? false;
  }

  Future<bool> requestCallScreeningRole() async {
    return (await _method.invokeMethod<bool>('requestCallScreeningRole')) ??
        false;
  }

  Future<void> openNotificationListenerSettings() async {
    await _method.invokeMethod<void>('openNotificationListenerSettings');
  }

  Future<void> openDndSettings() async {
    await _method.invokeMethod<void>('openDndSettings');
  }

  Future<void> requestBatteryOptimizationExemption() async {
    await _method.invokeMethod<void>('requestBatteryOptimizationExemption');
  }

  Future<void> requestPostNotificationsPermission() async {
    await _method.invokeMethod<void>('requestPostNotificationsPermission');
  }

  Future<void> openMobileNetworkSettings() async {
    await _method.invokeMethod<void>('openMobileNetworkSettings');
  }

  Future<ShieldState> saveForwardConfig(String targetNumber) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'saveForwardConfig',
      {'forwardTargetNumber': targetNumber},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<ShieldState> setForwardActiveState(bool active) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'setForwardActiveState',
      {'active': active},
    );
    if (map == null) return const ShieldState();
    return ShieldState.fromMap(map);
  }

  Future<void> requestCallPhonePermission() async {
    await _method.invokeMethod<void>('requestCallPhonePermission');
  }

  Future<bool> launchMmiCode(String code, {bool directCall = false}) async {
    final map = await _method.invokeMapMethod<Object?, Object?>(
      'launchMmiCode',
      {'code': code, 'directCall': directCall},
    );
    return (map?['launched'] as bool?) ?? false;
  }

  Future<ContactEntry?> pickContact() async {
    final map = await _method.invokeMapMethod<Object?, Object?>('pickContact');
    if (map == null) return null;
    final name = (map['name'] as String?)?.trim() ?? '';
    final phone = (map['phone'] as String?)?.trim() ?? '';
    if (name.isEmpty && phone.isEmpty) return null;
    return ContactEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      phone: phone,
    );
  }
}
