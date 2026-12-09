import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum SyncResult { synced, nothingPending, offline, notConfigured, failed }

enum SyncState { disabled, idle, pending, syncing, synced, offline, error }

/// Local saves are queued durably and acknowledged only after every table has
/// accepted and returned the uploaded rows. Repeated uploads are idempotent.
class SyncService extends ChangeNotifier with WidgetsBindingObserver {
  SyncService._() : _isOnlineOverride = null;

  @visibleForTesting
  SyncService.forTesting({
    required SupabaseClient client,
    required SharedPreferences preferences,
    required Future<bool> Function() isOnline,
  }) : _client = client,
       _prefs = preferences,
       _isOnlineOverride = isOnline;

  static final instance = SyncService._();
  static const _pendingLearnersKey = 'sync:pending-learners';
  static const _lastSyncedKey = 'sync:last-synced-at';
  static const _lastLearnersKey = 'sync:last-synced-learners';
  static const _requestTimeout = Duration(seconds: 30);

  String _url = const String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: String.fromEnvironment('NEXT_PUBLIC_SUPABASE_URL'),
  );
  String _key = const String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: String.fromEnvironment(
      'NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY',
    ),
  );
  SupabaseClient? _client;
  SharedPreferences? _prefs;
  final Future<bool> Function()? _isOnlineOverride;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _retryTimer;
  Future<void>? _initializing;
  Future<void> _queueWrites = Future<void>.value();
  Future<SyncResult>? _activeSync;
  bool _initialized = false;
  SyncState _state = SyncState.disabled;
  DateTime? _lastSyncedAt;
  List<String> _lastSyncedLearners = [];
  String? _lastError;

  bool get isConfigured =>
      _client != null || (_url.trim().isNotEmpty && _key.trim().isNotEmpty);
  SyncState get state => _state;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  List<String> get lastSyncedLearners => List.unmodifiable(_lastSyncedLearners);
  String? get lastError => _lastError;
  String? get studentUserId => _client?.auth.currentUser?.id;

  Future<void> initialize() {
    if (_initialized) return Future<void>.value();
    return _initializing ??= _initialize().whenComplete(
      () => _initializing = null,
    );
  }

  Future<void> _initialize() async {
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      _lastSyncedAt = DateTime.tryParse(prefs.getString(_lastSyncedKey) ?? '');
      _lastSyncedLearners = prefs.getStringList(_lastLearnersKey) ?? [];
      // Ordinary APK builds include this project's publishable configuration.
      // Explicit build defines override the bundled configuration as a pair.
      if (_url.isEmpty && _key.isEmpty) {
        final config =
            jsonDecode(
                  await rootBundle.loadString('config/supabase.public.json'),
                )
                as Map;
        _url = config['SUPABASE_URL'] as String? ?? '';
        _key = config['SUPABASE_ANON_KEY'] as String? ?? '';
      }
      if (!isConfigured) {
        _setState(SyncState.disabled);
        return;
      }
      await Supabase.initialize(url: _url, publishableKey: _key);
      _client = Supabase.instance.client;
      WidgetsBinding.instance.addObserver(this);
      _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
        (results) {
          if (results.any((result) => result != ConnectivityResult.none)) {
            unawaited(syncPending());
          } else {
            _setState(SyncState.offline);
          }
        },
        onError: (Object error) {
          debugPrint('Connectivity monitor unavailable: $error');
        },
      );
      _retryTimer = Timer.periodic(
        const Duration(minutes: 2),
        (_) => unawaited(syncPending()),
      );
      _initialized = true;
      _lastError = null;
      _setState(
        (prefs.getStringList(_pendingLearnersKey) ?? []).isEmpty
            ? SyncState.idle
            : SyncState.pending,
      );
      unawaited(syncPending());
    } catch (error) {
      _lastError = _describeError(error);
      _setState(SyncState.error);
    }
  }

  /// Serialize queue changes so saves for different learners cannot lose IDs.
  Future<void> enqueue(Map<String, dynamic> snapshot) {
    final learnerId = snapshot['learner_id'] as String;
    final encoded = jsonEncode(snapshot);
    final operation = _queueWrites.then((_) async {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      // An interrupted index-first write leaves a harmless empty index entry.
      final learners = prefs.getStringList(_pendingLearnersKey) ?? <String>[];
      if (!learners.contains(learnerId)) {
        learners.add(learnerId);
        if (!await prefs.setStringList(_pendingLearnersKey, learners)) {
          throw StateError('Could not queue student data.');
        }
      }
      if (!await prefs.setString(_pendingKey(learnerId), encoded)) {
        throw StateError('Could not queue student data.');
      }
    });
    _queueWrites = operation.catchError((Object _) {});
    return operation.then((_) {
      if (_activeSync == null) {
        _setState(isConfigured ? SyncState.pending : SyncState.disabled);
      }
      if (_initialized) unawaited(syncPending());
    });
  }

  Future<SyncResult> syncPending() {
    return _activeSync ??= _performSync().whenComplete(
      () => _activeSync = null,
    );
  }

  Future<SyncResult> _performSync() async {
    if (!isConfigured) {
      _setState(SyncState.disabled);
      return SyncResult.notConfigured;
    }
    try {
      await _queueWrites;
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      if ((prefs.getStringList(_pendingLearnersKey) ?? []).isEmpty) {
        // An empty queue alone is not evidence of a successful cloud upload.
        return SyncResult.nothingPending;
      }
      if (!await _isOnline()) {
        _setState(SyncState.offline);
        return SyncResult.offline;
      }
      if (_client == null) await initialize();
      final client = _client;
      if (client == null) {
        throw StateError(_lastError ?? 'Cloud sync could not start.');
      }
      _lastError = null;
      _setState(SyncState.syncing);
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously().timeout(_requestTimeout);
      }
      final userId = client.auth.currentUser?.id;
      if (userId == null) throw StateError('Supabase authentication failed.');

      final uploaded = <String>{};
      // Also drain newer saves that arrive during an earlier upload.
      while (true) {
        await _queueWrites;
        final learners = prefs.getStringList(_pendingLearnersKey) ?? <String>[];
        if (learners.isEmpty) break;
        for (final learnerId in learners) {
          final key = _pendingKey(learnerId);
          final raw = prefs.getString(key);
          if (raw != null) {
            await _uploadSnapshot(
              client,
              userId,
              Map<String, dynamic>.from(jsonDecode(raw) as Map),
            );
            uploaded.add(learnerId);
          }
          // Compare and acknowledge under the same lock used by enqueue.
          final acknowledge = _queueWrites.then((_) async {
            if (prefs.getString(key) != raw) return;
            await prefs.remove(key);
            final remaining = prefs.getStringList(_pendingLearnersKey) ?? [];
            remaining.remove(learnerId);
            await prefs.setStringList(_pendingLearnersKey, remaining);
          });
          _queueWrites = acknowledge.catchError((Object _) {});
          await acknowledge;
        }
      }
      _lastSyncedAt = DateTime.now().toUtc();
      _lastSyncedLearners = uploaded.toList();
      await prefs.setString(_lastSyncedKey, _lastSyncedAt!.toIso8601String());
      await prefs.setStringList(_lastLearnersKey, _lastSyncedLearners);
      _setState(SyncState.synced);
      return SyncResult.synced;
    } catch (error, stackTrace) {
      debugPrint('Student upload deferred: $error');
      debugPrintStack(stackTrace: stackTrace);
      _lastError = _describeError(error);
      _setState(SyncState.error);
      return SyncResult.failed;
    }
  }

  Future<bool> _isOnline() async {
    if (_isOnlineOverride != null) return _isOnlineOverride();
    try {
      final connections = await Connectivity().checkConnectivity();
      return connections.any((result) => result != ConnectivityResult.none);
    } catch (_) {
      // If a platform cannot report connectivity, let the request decide.
      return true;
    }
  }

  Future<void> _uploadSnapshot(
    SupabaseClient client,
    String userId,
    Map<String, dynamic> snapshot,
  ) async {
    final learnerId = snapshot['learner_id'] as String;
    await _upsertVerified(client, 'student_progress', [
      {
        ...Map<String, dynamic>.from(snapshot['progress'] as Map),
        'user_id': userId,
        'learner_id': learnerId,
        'device_updated_at': snapshot['device_updated_at'],
      },
    ], 'user_id,learner_id');

    final profile = snapshot['student_profile'];
    if (profile is Map) {
      await _upsertVerified(client, 'student_profiles', [
        {
          ...Map<String, dynamic>.from(profile),
          'user_id': userId,
          'learner_id': learnerId,
        },
      ], 'user_id,learner_id');
    }
    for (final section in const {
      'achievements': ('student_achievements', 'achievement_key'),
      'sessions': ('student_sessions', 'session_key'),
      'mistakes': ('student_mistakes', 'mistake_key'),
    }.entries) {
      final rows = (snapshot[section.key] as List? ?? [])
          .map(
            (item) => {
              ...Map<String, dynamic>.from(item as Map),
              'user_id': userId,
              'learner_id': learnerId,
            },
          )
          .toList();
      await _upsertVerified(
        client,
        section.value.$1,
        rows,
        'user_id,learner_id,${section.value.$2}',
      );
    }
  }

  Future<void> _upsertVerified(
    SupabaseClient client,
    String table,
    List<Map<String, dynamic>> rows,
    String conflict,
  ) async {
    // Stay below response-row limits and keep requests small.
    for (var offset = 0; offset < rows.length; offset += 100) {
      final batch = rows.sublist(offset, (offset + 100).clamp(0, rows.length));
      final returned = await client
          .from(table)
          .upsert(batch, onConflict: conflict)
          .select(conflict)
          .timeout(_requestTimeout);
      if (returned.length != batch.length) {
        throw StateError(
          'Supabase did not confirm all $table records. Try Sync now again.',
        );
      }
    }
  }

  static String _describeError(Object error) {
    if (error is TimeoutException) {
      return 'The upload took too long. Check your internet and try again.';
    }
    if (error is AuthException) {
      if (error.message.toLowerCase().contains('anonymous') &&
          error.message.toLowerCase().contains('disabled')) {
        return 'Ask your teacher to enable Anonymous Sign-ins in Supabase Authentication → Sign In / Providers → Anonymous.';
      }
      return 'Supabase sign-in failed: ${error.message}';
    }
    if (error is PostgrestException) {
      if (['42P01', 'PGRST205', '42703', 'PGRST204'].contains(error.code)) {
        return 'The Supabase student tables need updating. Apply the SQL files in supabase/migrations in filename order, then try again.';
      }
      if (error.code == '42501') {
        return 'Supabase denied this upload. Ask your teacher to check the student table permissions and row security policies.';
      }
      return 'Supabase could not save the data (${error.code}): ${error.message}';
    }
    return 'Upload failed. Your data is still saved on this device. Check your connection and try again.';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(syncPending());
  }

  void _setState(SyncState value) {
    _state = value;
    notifyListeners();
  }

  String _pendingKey(String learnerId) =>
      'sync:pending:${Uri.encodeComponent(learnerId)}';

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _retryTimer?.cancel();
    super.dispose();
  }
}
