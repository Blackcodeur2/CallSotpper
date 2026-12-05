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

  Future<String?> _showForwardNumberDialog() async {
    final ctrl = TextEditingController(text: _state.forwardTargetNumber);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF141B29),
        title: const Text('Numéro de renvoi 4G'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Indique le numéro vers lequel dévier les appels classiques pendant ton match (ex: numéro de messagerie vocale ou un second numéro éteint).',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Numéro cible (ex: 123, 950 ou +237...)',
                prefixIcon: Icon(Icons.phone_forwarded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final cleaned = ctrl.text.replaceAll(RegExp(r'[^0-9+]'), '').trim();
              if (cleaned.isEmpty) return;
              Navigator.pop(ctx, cleaned);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (saved != null && saved.isNotEmpty) {
      final updated = await _bridge.saveForwardConfig(saved);
      if (mounted) setState(() => _state = updated);
    }
    return saved;
  }

  Future<void> _activate4gForward() async {
    var target = _state.forwardTargetNumber;
    if (target.isEmpty) {
      final configured = await _showForwardNumberDialog();
      if (configured == null || configured.isEmpty) return;
      target = configured;
    }
    final ok = await _bridge.launchMmiCode(
      '**21*$target#',
      directCall: _state.permissions.callPhone,
    );
    if (!ok) return;
    final updated = await _bridge.setForwardActiveState(true);
    if (!mounted) return;
    setState(() => _state = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _state.permissions.callPhone
              ? 'Renvoi 4G lancé (**21*$target#). N\'oublie pas de couper avec ##21# après ton match !'
              : 'Code **21*$target# prêt dans le clavier : choisis ta SIM et appuie sur Appeler.',
        ),
      ),
    );
  }

  Future<void> _deactivate4gForward() async {
    final ok = await _bridge.launchMmiCode(
      '##21#',
      directCall: _state.permissions.callPhone,
    );
    if (!ok) return;
    final updated = await _bridge.setForwardActiveState(false);
    if (!mounted) return;
    setState(() => _state = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _state.permissions.callPhone
              ? 'Désactivation du renvoi 4G lancée (##21#).'
              : 'Code ##21# prêt dans le clavier : choisis ta SIM et appuie sur Appeler.',
        ),
      ),
    );
  }

  Future<void> _check4gForwardStatus() async {
    await _bridge.launchMmiCode(
      '*#21#',
      directCall: _state.permissions.callPhone,
    );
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
        onConfigureForwardNumber: _showForwardNumberDialog,
        onActivate4gForward: _activate4gForward,
        onDeactivate4gForward: _deactivate4gForward,
        onCheck4gForward: _check4gForwardStatus,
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
        onRequestCallPhone: () async {
          await _bridge.requestCallPhonePermission();
          await _refreshState();
        },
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
    required this.onConfigureForwardNumber,
    required this.onActivate4gForward,
    required this.onDeactivate4gForward,
    required this.onCheck4gForward,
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
  final Future<void> Function() onConfigureForwardNumber;
  final Future<void> Function() onActivate4gForward;
  final Future<void> Function() onDeactivate4gForward;
  final Future<void> Function() onCheck4gForward;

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
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                'assets/icon/app_icon.png',
                width: 44,
                height: 44,
                fit: BoxFit.cover,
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
        const SizedBox(height: 22),
        const Text(
          'BOUCLIER RÉSEAU 4G (ANTI-COUPURE)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.1,
            color: Colors.white54,
          ),
        ),
        const SizedBox(height: 10),
        _Network4gShieldCard(
          state: state,
          onConfigure: onConfigureForwardNumber,
          onActivate: onActivate4gForward,
          onDeactivate: onDeactivate4gForward,
          onCheckStatus: onCheck4gForward,
        ),
      ],
    );
  }
}

class _Network4gShieldCard extends StatelessWidget {
  const _Network4gShieldCard({
    required this.state,
    required this.onConfigure,
    required this.onActivate,
    required this.onDeactivate,
    required this.onCheckStatus,
  });

  final ShieldState state;
  final Future<void> Function() onConfigure;
  final Future<void> Function() onActivate;
  final Future<void> Function() onDeactivate;
  final Future<void> Function() onCheckStatus;

  @override
  Widget build(BuildContext context) {
    final forwardActive = state.isCallForwardActive;
    final hasTarget = state.forwardTargetNumber.isNotEmpty;
    final borderColor = forwardActive
        ? const Color(0xFFF59E0B)
        : Colors.white.withValues(alpha: 0.08);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF121A28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cell_tower, color: Color(0xFF38BDF8)),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Renvoi opérateur en jeu (4G)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: forwardActive
                      ? const Color(0x33F59E0B)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  forwardActive ? 'RENVOI ACTIF' : 'INACTIF',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: forwardActive
                        ? const Color(0xFFFBBF24)
                        : Colors.white54,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'En données mobiles sans VoLTE (ou Dual-SIM), dévie les appels GSM chez ton opérateur avant qu\'ils ne coupent la 4G. WhatsApp reste bloqué par CallStoper.',
            style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onConfigure,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFF0D1422),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.phone_forwarded,
                    size: 18,
                    color: Color(0xFF34D399),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasTarget
                          ? 'Cible : ${state.forwardTargetNumber}'
                          : 'Configurer le numéro de renvoi (messagerie…)',
                      style: TextStyle(
                        fontSize: 13,
                        color: hasTarget ? Colors.white : Colors.white60,
                        fontWeight:
                            hasTarget ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ),
                  const Icon(Icons.edit_outlined, size: 17, color: Colors.white54),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onActivate,
                  icon: const Icon(Icons.shield_outlined, size: 18),
                  label: const Text('Activer (**21*)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDeactivate,
                  icon: const Icon(Icons.power_settings_new, size: 18),
                  label: const Text('Couper (##21#)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  state.permissions.callPhone
                      ? 'Lancement direct 1-clic activé'
                      : 'Ouvre le clavier pour choisir SIM 1 / SIM 2',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white54),
                ),
              ),
              TextButton(
                onPressed: onCheckStatus,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text('Vérifier (*#21#)', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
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
