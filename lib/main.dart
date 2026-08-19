import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FirebaseAuth.instance.signOut();
  runApp(const KariApp());
}

enum EntryType { received, took }

enum _EntryAction { edit, delete }

class Karigar {
  const Karigar({
    required this.id,
    required this.name,
    required this.mobile,
    required this.purityEnabled,
    required this.entries,
  });

  final String id;
  final String name;
  final String mobile;
  final bool purityEnabled;
  final List<HisaabEntry> entries;

  double total(EntryType type) => entries
      .where((entry) => entry.type == type)
      .fold(0, (totalWeight, entry) => totalWeight + entry.calculatedValue);

  double get balance => total(EntryType.received) - total(EntryType.took);

  Karigar copyWith({List<HisaabEntry>? entries}) {
    return Karigar(
      id: id,
      name: name,
      mobile: mobile,
      purityEnabled: purityEnabled,
      entries: entries ?? this.entries,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'mobile': mobile,
    'purityEnabled': purityEnabled,
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };

  factory Karigar.fromJson(Map<String, dynamic> json) {
    return Karigar(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      mobile: json['mobile'] as String? ?? '',
      purityEnabled: json['purityEnabled'] as bool? ?? false,
      entries: ((json['entries'] as List<dynamic>?) ?? [])
          .map((entry) => HisaabEntry.fromJson(entry as Map<String, dynamic>))
          .toList(),
    );
  }
}

class HisaabEntry {
  const HisaabEntry({
    required this.id,
    required this.type,
    required this.points,
    required this.purity,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final EntryType type;
  final double points;
  final double? purity;
  final String note;
  final DateTime createdAt;

  double get calculatedValue => purity == null ? points : points * purity!;

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'points': points,
    'purity': purity,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory HisaabEntry.fromJson(Map<String, dynamic> json) {
    return HisaabEntry(
      id: json['id'] as String? ?? '',
      type: EntryType.values.firstWhere(
        (type) => type.name == json['type'],
        orElse: () => EntryType.received,
      ),
      points: (json['points'] as num?)?.toDouble() ?? 0,
      purity: (json['purity'] as num?)?.toDouble(),
      note: json['note'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class KariApp extends StatelessWidget {
  const KariApp({super.key, this.useFirestore = true, this.requireAuth = true});

  final bool useFirestore;
  final bool requireAuth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kari',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        scaffoldBackgroundColor: const Color(0xFFF4F6FA),
        useMaterial3: true,
      ),
      home: useFirestore && requireAuth
          ? const AuthGate()
          : KarigarListScreen(useFirestore: useFirestore),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) return const LoginScreen();

        return const KarigarListScreen(useFirestore: true);
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final auth = FirebaseAuth.instance;
      await auth.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Login failed')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Image.asset(
                          'assets/logo.png',
                          width: 112,
                          height: 112,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Login',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (!text.contains('@')) return 'Enter valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                        validator: (value) {
                          if ((value ?? '').length < 6) {
                            return 'Minimum 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _isSubmitting ? null : _submit,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class KarigarListScreen extends StatefulWidget {
  const KarigarListScreen({super.key, required this.useFirestore});

  final bool useFirestore;

  @override
  State<KarigarListScreen> createState() => _KarigarListScreenState();
}

class _KarigarListScreenState extends State<KarigarListScreen> {
  static const _collectionName = 'karigars';

  final LocalAuthentication _localAuth = LocalAuthentication();
  final List<Karigar> _karigars = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadKarigars();
  }

  Future<void> _loadKarigars() async {
    if (widget.useFirestore) {
      try {
        final snapshot = await _karigarCollection()
            .orderBy('createdAt', descending: true)
            .get();
        final cloudKarigars = snapshot.docs
            .map((doc) => Karigar.fromJson({'id': doc.id, ...doc.data()}))
            .toList();
        if (cloudKarigars.isNotEmpty) {
          _karigars
            ..clear()
            ..addAll(cloudKarigars);
        }
      } on FirebaseException catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Firestore unavailable: ${error.message}')),
          );
        }
      }
    }

    setState(() => _isLoading = false);
  }

  Future<void> _saveKarigars() async {
    if (widget.useFirestore) {
      await _saveKarigarsToCloud();
    }
  }

  Future<void> _saveKarigarsToCloud() async {
    final firestore = FirebaseFirestore.instance;
    final batch = firestore.batch();

    for (final karigar in _karigars) {
      final ref = _karigarCollection().doc(karigar.id);
      batch.set(ref, {
        ...karigar.toJson(),
        'createdAt': int.tryParse(karigar.id) ?? 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  CollectionReference<Map<String, dynamic>> _karigarCollection() {
    if (FirebaseAuth.instance.currentUser == null && widget.useFirestore) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Login required.',
      );
    }

    return FirebaseFirestore.instance.collection(_collectionName);
  }

  Future<void> _addKarigar() async {
    final result = await showDialog<_KarigarFormResult>(
      context: context,
      builder: (context) => const KarigarDialog(),
    );
    if (result == null) return;

    setState(() {
      _karigars.insert(
        0,
        Karigar(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: result.name,
          mobile: '',
          purityEnabled: result.purityEnabled,
          entries: const [],
        ),
      );
    });
    await _saveKarigars();
  }

  Future<void> _openKarigar(Karigar karigar) async {
    final updated = await Navigator.push<Karigar>(
      context,
      MaterialPageRoute(
        builder: (context) => KarigarHisaabScreen(
          karigar: karigar,
          onChanged: (updated) async {
            final index = _karigars.indexWhere((item) => item.id == updated.id);
            if (index >= 0) _karigars[index] = updated;
            await _saveKarigars();
          },
        ),
      ),
    );
    if (updated == null) return;

    setState(() {
      final index = _karigars.indexWhere((item) => item.id == updated.id);
      if (index >= 0) _karigars[index] = updated;
    });
    await _saveKarigars();
  }

  Future<void> _deleteKarigar(Karigar karigar) async {
    final authenticated = await _authenticateForDelete();
    if (!authenticated) return;
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Karigar?'),
        content: Text('Remove ${karigar.name} and all hisaab entries.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _karigars.removeWhere((item) => item.id == karigar.id));
    if (widget.useFirestore) {
      await _karigarCollection().doc(karigar.id).delete();
    }
    await _saveKarigars();
  }

  Future<bool> _authenticateForDelete() async {
    try {
      final messenger = ScaffoldMessenger.of(context);
      final canAuthenticate =
          await _localAuth.canCheckBiometrics ||
          await _localAuth.isDeviceSupported();
      if (!canAuthenticate) {
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Biometric authentication is not available.'),
            ),
          );
        }
        return false;
      }

      return _localAuth.authenticate(
        localizedReason: 'Authenticate to delete this Karigar',
        biometricOnly: true,
      );
    } on PlatformException catch (error) {
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.showSnackBar(
          SnackBar(content: Text('Authentication failed: ${error.message}')),
        );
      }
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Karigar List'),
        actions: [
          if (widget.useFirestore)
            IconButton(
              tooltip: 'Logout',
              onPressed: () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addKarigar,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Karigar'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _karigars.isEmpty
          ? const EmptyKarigarState()
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _karigars.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final karigar = _karigars[index];
                return Card(
                  child: ListTile(
                    title: Text(karigar.name),
                    subtitle: Text(
                      'Balance: ${formatWeight(karigar.balance)}',
                    ),
                    trailing: Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton(
                          onPressed: () => _openKarigar(karigar),
                          child: const Text('Open'),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () => _deleteKarigar(karigar),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class EmptyKarigarState extends StatelessWidget {
  const EmptyKarigarState({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('No Karigars added yet. Tap + to add your first Karigar.'),
      ),
    );
  }
}

class KarigarHisaabScreen extends StatefulWidget {
  const KarigarHisaabScreen({
    super.key,
    required this.karigar,
    required this.onChanged,
  });

  final Karigar karigar;
  final Future<void> Function(Karigar karigar) onChanged;

  @override
  State<KarigarHisaabScreen> createState() => _KarigarHisaabScreenState();
}

class _KarigarHisaabScreenState extends State<KarigarHisaabScreen> {
  late Karigar _karigar = widget.karigar;

  Future<void> _saveChanges() async {
    await widget.onChanged(_karigar);
  }

  Future<void> _addEntry(EntryType type) async {
    final result = await showDialog<_EntryFormResult>(
      context: context,
      builder: (context) =>
          EntryDialog(type: type, purityEnabled: _karigar.purityEnabled),
    );
    if (result == null) return;

    setState(() {
      _karigar = _karigar.copyWith(
        entries: [
          HisaabEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            type: type,
            points: result.points,
            purity: result.purity,
            note: result.note,
            createdAt: result.date,
          ),
          ..._karigar.entries,
        ],
      );
    });
    await _saveChanges();
  }

  Future<void> _editEntry(HisaabEntry entry) async {
    final result = await showDialog<_EntryFormResult>(
      context: context,
      builder: (context) => EntryDialog(
        type: entry.type,
        purityEnabled: _karigar.purityEnabled,
        entry: entry,
      ),
    );
    if (result == null) return;

    setState(() {
      _karigar = _karigar.copyWith(
        entries: _karigar.entries.map((item) {
          if (item.id != entry.id) return item;
          return HisaabEntry(
            id: item.id,
            type: item.type,
            points: result.points,
            purity: result.purity,
            note: result.note,
            createdAt: result.date,
          );
        }).toList(),
      );
    });
    await _saveChanges();
  }

  Future<void> _deleteEntry(HisaabEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Entry?'),
        content: const Text('Remove this hisaab entry.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _karigar = _karigar.copyWith(
        entries: _karigar.entries
            .where((item) => item.id != entry.id)
            .toList(),
      );
    });
    await _saveChanges();
  }

  void _close() => Navigator.pop(context, _karigar);

  @override
  Widget build(BuildContext context) {
    final received = _karigar.entries
        .where((entry) => entry.type == EntryType.received)
        .toList();
    final took = _karigar.entries
        .where((entry) => entry.type == EntryType.took)
        .toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_karigar.name),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _close,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: SummaryBox(
                        label: 'Received',
                        value: formatWeight(_karigar.total(EntryType.received)),
                        color: const Color(0xFF15803D),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SummaryBox(
                        label: 'Took',
                        value: formatWeight(_karigar.total(EntryType.took)),
                        color: const Color(0xFFB91C1C),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SummaryBox(
                        label: 'Balance',
                        value: formatWeight(_karigar.balance),
                        color: const Color(0xFF1D4ED8),
                        valueColor: _karigar.balance < 0
                            ? const Color(0xFFDC2626)
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: HisaabSection(
                  title: 'कारीगर से प्राप्त',
                  total: _karigar.total(EntryType.received),
                  entries: received,
                  color: const Color(0xFF16A34A),
                  icon: Icons.south_west,
                  onAdd: () => _addEntry(EntryType.received),
                  onEdit: _editEntry,
                  onDelete: _deleteEntry,
                ),
              ),
              Expanded(
                child: HisaabSection(
                  title: 'कारीगर ने लिया',
                  total: _karigar.total(EntryType.took),
                  entries: took,
                  color: const Color(0xFFDC2626),
                  icon: Icons.north_east,
                  onAdd: () => _addEntry(EntryType.took),
                  onEdit: _editEntry,
                  onDelete: _deleteEntry,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HisaabSection extends StatelessWidget {
  const HisaabSection({
    super.key,
    required this.title,
    required this.total,
    required this.entries,
    required this.color,
    required this.icon,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final String title;
  final double total;
  final List<HisaabEntry> entries;
  final Color color;
  final IconData icon;
  final VoidCallback onAdd;
  final ValueChanged<HisaabEntry> onEdit;
  final ValueChanged<HisaabEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    Text(
                      formatWeight(total),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: Text(
                            'No entries yet',
                            style: TextStyle(color: Colors.white),
                          ),
                        )
                      : ListView.separated(
                          itemCount: entries.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            return Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(formatDate(entry.createdAt)),
                                      ),
                                      Expanded(
                                        child: Text(
                                          entry.note.isEmpty ? '-' : entry.note,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          formatWeight(entry.points),
                                          textAlign: TextAlign.right,
                                          style: TextStyle(
                                            color: color,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          entry.purity == null
                                              ? '-'
                                              : formatPurity(entry.purity!),
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            color: Color(0xFF4B5563),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      PopupMenuButton<_EntryAction>(
                                        tooltip: 'Entry actions',
                                        onSelected: (action) {
                                          switch (action) {
                                            case _EntryAction.edit:
                                              onEdit(entry);
                                            case _EntryAction.delete:
                                              onDelete(entry);
                                          }
                                        },
                                        itemBuilder: (context) => const [
                                          PopupMenuItem(
                                            value: _EntryAction.edit,
                                            child: Text('Edit'),
                                          ),
                                          PopupMenuItem(
                                            value: _EntryAction.delete,
                                            child: Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  if (entry.purity != null) ...[
                                    const SizedBox(height: 4),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        'Result: ${formatWeight(entry.calculatedValue)}',
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              heroTag: title,
              backgroundColor: Colors.white,
              foregroundColor: color,
              onPressed: onAdd,
              child: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryBox extends StatelessWidget {
  const SummaryBox({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: valueColor ?? color,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class KarigarDialog extends StatefulWidget {
  const KarigarDialog({super.key});

  @override
  State<KarigarDialog> createState() => _KarigarDialogState();
}

class _KarigarDialogState extends State<KarigarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  bool _purityEnabled = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Karigar'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Karigar name'),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Purity'),
              value: _purityEnabled,
              onChanged: (value) => setState(() => _purityEnabled = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _KarigarFormResult(
                name: _name.text.trim(),
                purityEnabled: _purityEnabled,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class EntryDialog extends StatefulWidget {
  const EntryDialog({
    super.key,
    required this.type,
    required this.purityEnabled,
    this.entry,
  });

  final EntryType type;
  final bool purityEnabled;
  final HisaabEntry? entry;

  @override
  State<EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<EntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _points = TextEditingController();
  final _purity = TextEditingController();
  final _note = TextEditingController();
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _selectedDate = entry?.createdAt ?? DateTime.now();
    if (entry != null) {
      _points.text = formatWeight(entry.points);
      if (entry.purity != null) _purity.text = formatPurity(entry.purity!);
      _note.text = entry.note;
    }
  }

  @override
  void dispose() {
    _points.dispose();
    _purity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isReceived = widget.type == EntryType.received;
    return AlertDialog(
      title: Text(
        widget.entry == null
            ? (isReceived ? 'Add Received Weight' : 'Add Took Weight')
            : (isReceived ? 'Edit Received Weight' : 'Edit Took Weight'),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date',
                  prefixIcon: Icon(Icons.event_outlined),
                ),
                child: Text(formatDate(_selectedDate)),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _points,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Weight',
                hintText: 'Example: 12.50',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
              ],
              validator: (value) {
                final points = double.tryParse(value?.trim() ?? '');
                if (points == null || points <= 0) {
                  return 'Enter valid decimal weight';
                }
                return null;
              },
            ),
            if (widget.purityEnabled) ...[
              const SizedBox(height: 10),
              TextFormField(
                controller: _purity,
                decoration: const InputDecoration(
                  labelText: 'Purity optional',
                  hintText: 'Example: 91.60',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,3}')),
                ],
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final purity = double.tryParse(text);
                  if (purity == null || purity <= 0) {
                    return 'Enter valid purity';
                  }
                  return null;
                },
              ),
            ],
            const SizedBox(height: 10),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Note optional'),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _EntryFormResult(
                date: _selectedDate,
                points: double.parse(_points.text.trim()),
                purity: _purity.text.trim().isEmpty
                    ? null
                    : double.parse(_purity.text.trim()),
                note: _note.text.trim(),
              ),
            );
          },
          child: Text(widget.entry == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(DateTime.now().year + 20),
    );
    if (picked == null) return;
    setState(() => _selectedDate = picked);
  }
}

class _KarigarFormResult {
  const _KarigarFormResult({
    required this.name,
    required this.purityEnabled,
  });

  final String name;
  final bool purityEnabled;
}

class _EntryFormResult {
  const _EntryFormResult({
    required this.date,
    required this.points,
    required this.purity,
    required this.note,
  });

  final DateTime date;
  final double points;
  final double? purity;
  final String note;
}

String formatWeight(double value) {
  return value.toStringAsFixed(3);
}

String formatPurity(double value) {
  return value.toStringAsFixed(3);
}

String formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  final year = (date.year % 100).toString().padLeft(2, '0');
  return '$day/$month/$year';
}
