enum ShieldMode {
  blockAll('BLOCK_ALL'),
  blockList('BLOCK_LIST');

  const ShieldMode(this.wireValue);
  final String wireValue;

  static ShieldMode fromWire(String? value) {
    if (value == 'BLOCK_LIST') return ShieldMode.blockList;
    return ShieldMode.blockAll;
  }
}

class ContactEntry {
  const ContactEntry({
    required this.id,
    required this.name,
    required this.phone,
  });

  final String id;
  final String name;
  final String phone;

  factory ContactEntry.fromMap(Map<Object?, Object?> map) {
    return ContactEntry(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
      };

  String get displayTitle => name.isNotEmpty ? name : phone;
}

class BlockedEvent {
  const BlockedEvent({
    required this.id,
    required this.timestamp,
    required this.callerName,
    required this.callerNumber,
    required this.source,
    required this.action,
    required this.mode,
  });

  final String id;
  final int timestamp;
  final String callerName;
  final String callerNumber;
  final String source; // PHONE, WHATSAPP, VOIP
  final String action; // REJECTED, DECLINED, MUTED
  final String mode;

  factory BlockedEvent.fromMap(Map<Object?, Object?> map) {
    return BlockedEvent(
      id: (map['id'] as String?) ?? '',
      timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
      callerName: (map['callerName'] as String?) ?? 'Inconnu',
      callerNumber: (map['callerNumber'] as String?) ?? '',
      source: (map['source'] as String?) ?? 'PHONE',
      action: (map['action'] as String?) ?? 'REJECTED',
      mode: (map['mode'] as String?) ?? 'BLOCK_ALL',
    );
  }

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestamp);
}

class PermissionsStatus {
  const PermissionsStatus({
    this.callScreening = false,
    this.notificationListener = false,
    this.dndAccess = false,
    this.batteryOptimization = false,
    this.postNotifications = true,
    this.callPhone = false,
  });

  final bool callScreening;
  final bool notificationListener;
  final bool dndAccess;
  final bool batteryOptimization;
  final bool postNotifications;
  final bool callPhone;

  factory PermissionsStatus.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const PermissionsStatus();
    return PermissionsStatus(
      callScreening: (map['callScreening'] as bool?) ?? false,
      notificationListener: (map['notificationListener'] as bool?) ?? false,
      dndAccess: (map['dndAccess'] as bool?) ?? false,
      batteryOptimization: (map['batteryOptimization'] as bool?) ?? false,
      postNotifications: (map['postNotifications'] as bool?) ?? true,
      callPhone: (map['callPhone'] as bool?) ?? false,
    );
  }

  bool get hasEssentialPermissions => callScreening && notificationListener;

  int get grantedCount {
    var count = 0;
    if (callScreening) count++;
    if (notificationListener) count++;
    if (dndAccess) count++;
    if (batteryOptimization) count++;
    return count;
  }
}

class ShieldState {
  const ShieldState({
    this.isActive = false,
    this.mode = ShieldMode.blockAll,
    this.blockClassicCalls = true,
    this.blockWhatsappCalls = true,
    this.blockAllNotifications = true,
    this.enableDnd = true,
    this.sessionBlockedCount = 0,
    this.forwardTargetNumber = '',
    this.isCallForwardActive = false,
    this.whitelist = const [],
    this.blacklist = const [],
    this.logs = const [],
    this.permissions = const PermissionsStatus(),
    this.androidSdkInt = 31,
  });

  final bool isActive;
  final ShieldMode mode;
  final bool blockClassicCalls;
  final bool blockWhatsappCalls;
  final bool blockAllNotifications;
  final bool enableDnd;
  final int sessionBlockedCount;
  final String forwardTargetNumber;
  final bool isCallForwardActive;
  final List<ContactEntry> whitelist;
  final List<ContactEntry> blacklist;
  final List<BlockedEvent> logs;
  final PermissionsStatus permissions;
  final int androidSdkInt;

  factory ShieldState.fromMap(Map<Object?, Object?> map) {
    final rawWhitelist = (map['whitelist'] as List?) ?? const [];
    final rawBlacklist = (map['blacklist'] as List?) ?? const [];
    final rawLogs = (map['logs'] as List?) ?? const [];

    return ShieldState(
      isActive: (map['isActive'] as bool?) ?? false,
      mode: ShieldMode.fromWire(map['mode'] as String?),
      blockClassicCalls: (map['blockClassicCalls'] as bool?) ?? true,
      blockWhatsappCalls: (map['blockWhatsappCalls'] as bool?) ?? true,
      blockAllNotifications: (map['blockAllNotifications'] as bool?) ?? true,
      enableDnd: (map['enableDnd'] as bool?) ?? true,
      sessionBlockedCount: (map['sessionBlockedCount'] as num?)?.toInt() ?? 0,
      forwardTargetNumber: (map['forwardTargetNumber'] as String?) ?? '',
      isCallForwardActive: (map['isCallForwardActive'] as bool?) ?? false,
      whitelist: rawWhitelist
          .whereType<Map<Object?, Object?>>()
          .map(ContactEntry.fromMap)
          .toList(),
      blacklist: rawBlacklist
          .whereType<Map<Object?, Object?>>()
          .map(ContactEntry.fromMap)
          .toList(),
      logs: rawLogs
          .whereType<Map<Object?, Object?>>()
          .map(BlockedEvent.fromMap)
          .toList(),
      permissions: PermissionsStatus.fromMap(
        map['permissions'] as Map<Object?, Object?>?,
      ),
      androidSdkInt: (map['androidSdkInt'] as num?)?.toInt() ?? 31,
    );
  }
}
