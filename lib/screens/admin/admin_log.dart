import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../data/api.dart';
import '../../theme.dart';
import '../../widgets/skeleton_loader.dart';

class AdminLogPage extends StatefulWidget {
  const AdminLogPage({super.key});

  @override
  State<AdminLogPage> createState() => _AdminLogPageState();
}

class _AdminLogPageState extends State<AdminLogPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;
  Timer? _timer;
  Timer? _relativeTimeTimer;
  int _ageElapsedSeconds = 0;
  Map<int, int> _ageBaseSeconds = {};
  bool _fetching = false;
  bool _clockSynced = false;
  String? _deviceId;
  int _page = 1;
  int _total = 0;
  int? _latestSeenId;
  final Set<int> _newFromOthers = {};
  static const _pageSize = 50;
  int get _pageCount => (_total / _pageSize).ceil().clamp(1, 1 << 30).toInt();

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
    // Relative labels depend on the current time, not just refreshed log data.
    _relativeTimeTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _ageElapsedSeconds++;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _relativeTimeTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    if (mounted) setState(() => _loading = true);
    try {
      if (!_clockSynced) {
        await Api.syncClock();
        _clockSynced = true;
      }
      final currentDeviceId = await Api.ensureClientDeviceId();
      final result =
          await Api.get('/api/admin/logs?page=$_page&pageSize=$_pageSize')
              as Map;
      final rows = result['items'] as List;
      final fetched = [for (final row in rows) Map<String, dynamic>.from(row)];
      if (!mounted) return;
      final sampledAt = Api.now.toUtc();
      final nextAgeBases = <int, int>{};
      for (final row in fetched) {
        final id = (row['id'] as num?)?.toInt();
        if (id == null) continue;
        final serverAge = int.tryParse(row['ageSeconds']?.toString() ?? '');
        final createdAt =
            DateTime.tryParse(row['createdAt']?.toString() ?? '')?.toUtc();
        // Never clamp with `1 << 62`: on the web, Dart shifts are 32-bit JS
        // operations, so that bound is 0 and every age became "0 seconds ago".
        final timestampAge = createdAt == null
            ? 0
            : math.max(0, sampledAt.difference(createdAt).inSeconds);
        final previousAge = (_ageBaseSeconds[id] ?? 0) + _ageElapsedSeconds;
        // Preserve each row's elapsed age across server refreshes. A transient
        // zero or stale age in an API response must never reset the browser clock.
        nextAgeBases[id] = <int>[
          serverAge ?? 0,
          timestampAge,
          previousAge,
        ].reduce((a, b) => a > b ? a : b);
      }
      setState(() {
        _ageBaseSeconds = nextAgeBases;
        _ageElapsedSeconds = 0;
        if (_latestSeenId != null && _page == 1) {
          for (final row in fetched) {
            final id = (row['id'] as num?)?.toInt();
            if (id != null &&
                id > _latestSeenId! &&
                row['adminUsername'] != Api.displayName) {
              _newFromOthers.add(id);
            }
          }
        }
        final newest = fetched
            .map((row) => (row['id'] as num?)?.toInt() ?? 0)
            .fold<int>(0, (a, b) => a > b ? a : b);
        if (newest > (_latestSeenId ?? 0)) _latestSeenId = newest;
        _items = fetched;
        _deviceId = currentDeviceId;
        _total = result['total'] as int? ?? 0;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    } finally {
      _fetching = false;
    }
  }

  void _changePage(int page) {
    if (_fetching || page < 1 || page > _pageCount || page == _page) return;
    setState(() => _page = page);
    _load();
  }

  String _when(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return 'Unknown time';
    String two(int n) => n.toString().padLeft(2, '0');
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '${months[date.month - 1]} ${two(date.day)}, ${date.year} - '
        '${two(hour)}:${two(date.minute)}:${two(date.second)} ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  String _ago(Map<String, dynamic> row) {
    final id = (row['id'] as num?)?.toInt();
    final baseline = id == null ? 0 : (_ageBaseSeconds[id] ?? 0);
    final seconds = math.max(0, baseline + _ageElapsedSeconds);
    late int count;
    late String unit;
    if (seconds < 60) {
      count = seconds;
      unit = 'second';
    } else if (seconds < 3600) {
      count = (seconds / 60).floor();
      unit = 'minute';
    } else if (seconds < 86400) {
      count = (seconds / 3600).floor();
      unit = 'hour';
    } else if (seconds < 604800) {
      count = (seconds / 86400).floor();
      unit = 'day';
    } else if (seconds < 31557600) {
      count = (seconds / 604800).floor();
      unit = 'week';
    } else {
      final years = seconds / 31557600;
      if (years < 10) {
        count = years.floor();
        unit = 'year';
      } else if (years < 100) {
        count = (years / 10).floor();
        unit = 'decade';
      } else if (years < 1000) {
        count = (years / 100).floor();
        unit = 'century';
      } else {
        count = (years / 1000).floor();
        unit = 'millennium';
      }
    }
    return '$count $unit${count == 1 ? '' : 's'} ago';
  }

  IconData _clientIcon(dynamic value) => switch (value?.toString()) {
        'phone' => Icons.phone_iphone,
        'web' => Icons.language,
        'pc' => Icons.computer,
        _ => Icons.devices_other,
      };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('Recent admin changes',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading && _items.isEmpty
                ? const SkeletonLoader(rows: 6)
                : _error != null && _items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(_error!,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: C.danger)),
                          ),
                        ],
                      )
                    : _items.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                    'Admin changes will appear here as they are made.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: C.muted)),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: _items.length,
                            separatorBuilder: (_, __) => Divider(color: C.line),
                            itemBuilder: (context, i) {
                              final row = _items[i];
                              final status = row['statusCode'] as int? ?? 0;
                              final isSuper = row['isSuperAdmin'] == true;
                              final clientType = row['clientType'];
                              final deviceId = row['deviceId']?.toString();
                              final knownDevice = deviceId != null &&
                                  deviceId.isNotEmpty &&
                                  deviceId != 'unknown';
                              final sameDevice =
                                  knownDevice && deviceId == _deviceId;
                              final description =
                                  row['description']?.toString();
                              final username =
                                  row['adminUsername']?.toString() ?? 'Admin';
                              final itemId = (row['id'] as num?)?.toInt();
                              final newOther = itemId != null &&
                                  _newFromOthers.contains(itemId);
                              final startsWithName =
                                  description?.startsWith(username) == true;
                              return ListTile(
                                leading: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                          width: 12,
                                          child: Center(
                                              child: newOther
                                                  ? Container(
                                                      width: 9,
                                                      height: 9,
                                                      decoration:
                                                          const BoxDecoration(
                                                              color: Colors.red,
                                                              shape: BoxShape
                                                                  .circle))
                                                  : const SizedBox(
                                                      width: 9, height: 9))),
                                      CircleAvatar(
                                        backgroundColor:
                                            status >= 400 ? C.danger : C.tint,
                                        child: Icon(
                                            status >= 400
                                                ? Icons.error_outline
                                                : Icons
                                                    .admin_panel_settings_outlined,
                                            color: status >= 400
                                                ? Colors.white
                                                : C.blue),
                                      ),
                                    ]),
                                title: Text.rich(
                                    TextSpan(children: [
                                      if (startsWithName)
                                        TextSpan(
                                            text: username,
                                            style: TextStyle(
                                                color:
                                                    isSuper ? C.blue : C.ok)),
                                      if (startsWithName)
                                        const TextSpan(text: ' '),
                                      TextSpan(
                                          text: description?.isNotEmpty == true
                                              ? (startsWithName
                                                  ? description!
                                                      .substring(
                                                          username.length)
                                                      .trimLeft()
                                                  : description!)
                                              : 'made an administrative change.'),
                                    ]),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                      spacing: 6,
                                      runSpacing: 3,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Icon(_clientIcon(clientType),
                                            size: 15, color: C.muted),
                                        Tooltip(
                                          message: knownDevice
                                              ? 'Device ID: $deviceId'
                                              : 'Device ID unavailable for this older activity.',
                                          child: Text(
                                            !knownDevice
                                                ? 'Device unknown'
                                                : sameDevice
                                                    ? 'This device'
                                                    : 'Other device · ${deviceId.substring(0, deviceId.length < 8 ? deviceId.length : 8)}',
                                            style: TextStyle(
                                                color:
                                                    sameDevice ? C.ok : C.muted,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        Text(_when(row['createdAt']),
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800)),
                                        Text('· ${_ago(row)}',
                                            style: TextStyle(
                                                color: C.muted, fontSize: 12)),
                                      ]),
                                ),
                                trailing: status >= 400
                                    ? Icon(Icons.error_outline, color: C.danger)
                                    : null,
                              );
                            },
                          ),
          ),
        ),
        if (_total > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Page $_page of $_pageCount  ·  $_total changes',
                    style: TextStyle(color: C.muted, fontSize: 12),
                  ),
                ),
                IconButton(
                  tooltip: 'First page',
                  onPressed: _page <= 1 ? null : () => _changePage(1),
                  icon: const Icon(Icons.first_page),
                ),
                IconButton(
                  tooltip: 'Previous page',
                  onPressed: _page <= 1 ? null : () => _changePage(_page - 1),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Next page',
                  onPressed:
                      _page >= _pageCount ? null : () => _changePage(_page + 1),
                  icon: const Icon(Icons.chevron_right),
                ),
                IconButton(
                  tooltip: 'Last page',
                  onPressed: _page >= _pageCount
                      ? null
                      : () => _changePage(_pageCount),
                  icon: const Icon(Icons.last_page),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
