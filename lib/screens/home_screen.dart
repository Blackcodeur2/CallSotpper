import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/shield_models.dart';
import '../services/shield_bridge.dart';
import 'lists_screen.dart';
import 'logs_screen.dart';
import 'permissions_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.bridge});

  final ShieldBridge? bridge;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final ShieldBridge _bridge;
  StreamSubscription<ShieldState>? _subscription;
  ShieldState _state = const ShieldState();
  int _tabIndex = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bridge = widget.bridge ?? ShieldBridge();
    _initState();
  }

  Future<void> _initState() async {
    try {
      final initial = await _bridge.getState();
      if (mounted) {
        setState(() {
          _state = initial;
          _loading = false;
        });
      }
      _subscription = _bridge.stateStream().listen(
        (updated) {
          if (mounted) {
            setState(() => _state = updated);
          }
        },
        onError: (_) {},
      );
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshState();
    }
  }

  Future<void> _refreshState() async {
    try {
      final updated = await _bridge.getState();
      if (mounted) {
        setState(() => _state = updated);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _toggleShield() async {
    final target = !_state.isActive;
    if (target && !_state.permissions.hasEssentialPermissions) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xFF141B29),
          title: const Text('Autorisations requises'),
          content: const Text(
            'Pour bloquer les appels classiques et WhatsApp, active d\'abord le Filtrage d\'appels et l\'Accès aux notifications.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Configurer'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Activer quand même'),
            ),
          ],
        ),
      );
      if (proceed != true) {
        setState(() => _tabIndex = 3);
        return;
      }
    }

    if (target &&
        _state.mode == ShieldMode.blockList &&
        _state.blacklist.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ta liste noire est vide : ajoute ton ami dans l\'onglet Listes !',
            ),
          ),
        );
      }
    }

    final updated = await _bridge.setActive(target);
    if (mounted) setState(() => _state = updated);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardTab(
        state: _state,
        loading: _loading,
        onToggleShield: _toggleShield,
        onSelectMode: (mode) async {
          final updated = await _bridge.setMode(mode);
          if (mounted) setState(() => _state = updated);
        },
        onUpdateSettings: ({
          bool? blockClassicCalls,
          bool? blockWhatsappCalls,
          bool? blockAllNotifications,
          bool? enableDnd,
        }) async {
          final updated = await _bridge.updateSettings(
            blockClassicCalls: blockClassicCalls,
            blockWhatsappCalls: blockWhatsappCalls,
            blockAllNotifications: blockAllNotifications,
            enableDnd: enableDnd,
          );
          if (mounted) setState(() => _state = updated);
        },
        onOpenPermissionsTab: () => setState(() => _tabIndex = 3),
        onOpenListsTab: () => setState(() => _tabIndex = 1),
      ),
      ListsScreen(
        state: _state,
        onSaveBlacklist: (contacts) async {
          final updated = await _bridge.saveBlacklist(contacts);
          if (mounted) setState(() => _state = updated);
        },
        onSaveWhitelist: (contacts) async {
          final updated = await _bridge.saveWhitelist(contacts);
          if (mounted) setState(() => _state = updated);
        },
        onPickContact: _bridge.pickContact,
        onTestRule: (name, phone) =>
            _bridge.testRule(name: name, phone: phone),
      ),
      LogsScreen(
        state: _state,
        onClearLogs: () async {
          final updated = await _bridge.clearLogs();
          if (mounted) setState(() => _state = updated);
        },
      ),
      PermissionsScreen(
        state: _state,
        onRequestCallScreening: () async {
          await _bridge.requestCallScreeningRole();
          await _refreshState();
        },
        onOpenNotificationListener: _bridge.openNotificationListenerSettings,
        onOpenDndSettings: _bridge.openDndSettings,
        onRequestBatteryExemption: _bridge.requestBatteryOptimizationExemption,
        onRequestPostNotifications: () async {
          await _bridge.requestPostNotificationsPermission();
          await _refreshState();
        },
        onOpenMobileNetworkSettings: _bridge.openMobileNetworkSettings,
        onRefresh: _refreshState,
      ),
    ];

    final missingPerms = !_state.permissions.hasEssentialPermissions;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A101D),
              Color(0xFF070B14),
            ],
          ),
        ),
        child: SafeArea(
          child: IndexedStack(
            index: _tabIndex,
            children: pages,
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF0E1524),
        indicatorColor: const Color(0xFF10B981).withValues(alpha: 0.22),
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield, color: Color(0xFF34D399)),
            label: 'Bouclier',
          ),
          const NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people, color: Color(0xFF34D399)),
            label: 'Listes',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _state.logs.isNotEmpty,
              label: Text('${_state.logs.length}'),
              child: const Icon(Icons.history_outlined),
            ),
            selectedIcon: const Icon(Icons.history, color: Color(0xFF34D399)),
            label: 'Journal',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: missingPerms,
              backgroundColor: const Color(0xFFF59E0B),
              child: const Icon(Icons.tune_outlined),
            ),
            selectedIcon: const Icon(Icons.tune, color: Color(0xFF34D399)),
            label: 'Réglages',
          ),
        ],
      ),
    );
  }
}

class _DashboardTab extends StatelessWidget {
  const _DashboardTab({
    required this.state,
    required this.loading,
    required this.onToggleShield,
    required this.onSelectMode,
    required this.onUpdateSettings,
    required this.onOpenPermissionsTab,
    required this.onOpenListsTab,
  });

  final ShieldState state;
  final bool loading;
  final Future<void> Function() onToggleShield;
  final Future<void> Function(ShieldMode mode) onSelectMode;
  final Future<void> Function({
    bool? blockClassicCalls,
    bool? blockWhatsappCalls,
    bool? blockAllNotifications,
    bool? enableDnd,
  }) onUpdateSettings;
  final VoidCallback onOpenPermissionsTab;
  final VoidCallback onOpenListsTab;

  @override
  Widget build(BuildContext context) {
    final active = state.isActive;
    final primaryColor =
        active ? const Color(0xFF10B981) : const Color(0xFF475569);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.sports_esports,
                color: Color(0xFF34D399),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CallStoper',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                  Text(
                    'Bouclier Gaming anti-appels & WhatsApp',
                    style: TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: active
                    ? const Color(0x2810B981)
                    : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? const Color(0xFF10B981) : Colors.white12,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? const Color(0xFF34D399) : Colors.white38,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    active ? 'ACTIF' : 'VEILLE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: active ? const Color(0xFF34D399) : Colors.white54,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!loading && !state.permissions.hasEssentialPermissions) ...[
          const SizedBox(height: 14),
          InkWell(
            onTap: onOpenPermissionsTab,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0x26F59E0B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Color(0xFFFBBF24)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Permissions Android manquantes : appuie ici pour activer le blocage d\'appels & WhatsApp.',
                      style: TextStyle(fontSize: 13, height: 1.3),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Color(0xFFFBBF24)),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        Center(
          child: GestureDetector(
            onTap: onToggleShield,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              width: 196,
              height: 196,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: active
                      ? [
                          const Color(0xFF10B981).withValues(alpha: 0.35),
                          const Color(0xFF064E3B).withValues(alpha: 0.9),
                        ]
                      : [
                          const Color(0xFF1E293B),
                          const Color(0xFF0F172A),
                        ],
                ),
                border: Border.all(
                  color: primaryColor,
                  width: active ? 3.5 : 2,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color:
                              const Color(0xFF10B981).withValues(alpha: 0.42),
                          blurRadius: 36,
                          spreadRadius: 4,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    active ? Icons.gpp_good : Icons.power_settings_new,
                    size: 62,
                    color: active ? const Color(0xFF6EE7B7) : Colors.white70,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    active ? 'BOUCLIER ACTIF' : 'ACTIVER',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: active ? Colors.white : Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    active
                        ? '${state.sessionBlockedCount} bloqué(s) cette session'
                        : 'Appuie avant ton match',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: active ? const Color(0xFFA7F3D0) : Colors.white54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'MODE DE BLOCAGE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
            color: Colors.white54,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _ModeCard(
                title: 'Tout bloquer',
                subtitle: state.whitelist.isEmpty
                    ? 'Bloque tout le monde'
                    : 'Sauf ${state.whitelist.length} autorisé(s)',
                icon: Icons.do_not_disturb_on,
                selected: state.mode == ShieldMode.blockAll,
                accentColor: const Color(0xFF10B981),
                onTap: () => onSelectMode(ShieldMode.blockAll),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ModeCard(
                title: 'Liste noire',
                subtitle: state.blacklist.isEmpty
                    ? 'Aucun contact ciblé'
                    : '${state.blacklist.length} contact(s) bloqué(s)',
                icon: Icons.person_off,
                selected: state.mode == ShieldMode.blockList,
                accentColor: const Color(0xFFEF4444),
                onTap: () => onSelectMode(ShieldMode.blockList),
              ),
            ),
          ],
        ),
        if (state.mode == ShieldMode.blockList && state.blacklist.isEmpty) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onOpenListsTab,
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Ajouter ton ami à la liste noire'),
          ),
        ],
        const SizedBox(height: 22),
        const Text(
          'PROTECTIONS PENDANT LA PARTIE',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
            color: Colors.white54,
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: const Color(0xFF121A28),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Column(
            children: [
              SwitchListTile(
                value: state.blockClassicCalls,
                onChanged: (v) => onUpdateSettings(blockClassicCalls: v),
                secondary: const Icon(Icons.phone_disabled,
                    color: Color(0xFF38BDF8)),
                title: const Text('Appels classiques (GSM / 4G)'),
                subtitle: const Text(
                  'Rejet silencieux instantané sans quitter le jeu',
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
              const Divider(height: 1, color: Colors.white10),
              SwitchListTile(
                value: state.blockWhatsappCalls,
                onChanged: (v) => onUpdateSettings(blockWhatsappCalls: v),
                secondary:
                    const Icon(Icons.call_end, color: Color(0xFF25D366)),
                title: const Text('Appels WhatsApp & Business'),
                subtitle: const Text(
                  'Refuse automatiquement l\'appel vocal ou vidéo entrant',
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
              const Divider(height: 1, color: Colors.white10),
              SwitchListTile(
                value: state.blockAllNotifications,
                onChanged: (v) => onUpdateSettings(blockAllNotifications: v),
                secondary: const Icon(Icons.notifications_off_outlined,
                    color: Color(0xFFA78BFA)),
                title: const Text('Supprimer les notifications'),
                subtitle: const Text(
                  'Efface les bannières entrantes (SMS, messages, réseaux)',
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
              const Divider(height: 1, color: Colors.white10),
              SwitchListTile(
                value: state.enableDnd,
                onChanged: (v) => onUpdateSettings(enableDnd: v),
                secondary: const Icon(Icons.bedtime_outlined,
                    color: Color(0xFFFBBF24)),
                title: const Text('Ne Pas Déranger automatique'),
                subtitle: const Text(
                  'Coupe sons et pop-ups plein écran tant que le bouclier est ON',
                  style: TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.accentColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: 0.16)
              : const Color(0xFF121A28),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? accentColor : Colors.white10,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: selected ? accentColor : Colors.white60),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle, size: 18, color: accentColor),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
